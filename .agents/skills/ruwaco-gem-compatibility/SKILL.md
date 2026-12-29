---
name: ruwaco-gem-compatibility
description: Ruwaco で Ruby gem の Wasm 互換性を新規検証・再検証するときに使う。Wasmtime と Chromium での標準実行、共有ライブラリ除外、カスタムビルドの検証、results.toml と gems.csv の更新を扱う。
---

# Ruwaco の gem 互換性検証

リポジトリルートで実行する。候補の提案や既存データの照会だけを頼まれた場合は、CSV と該当テストを読み、未検証の範囲を区別して答える。検証を依頼されたら、指定された範囲で以下を進める。

## 実験を準備する

- `git status --short` で既存の変更を確認する。`README.md`、`CONTRIBUTING.md`、`4.1/environments.toml` で実行条件を確認する。Gemfile やインストール処理もコードを実行するため、認証情報のない使い捨ての Linux x86_64 環境を使う。
- 以下の `gem_name` は対象の正確な RubyGems 名に置き換える。既存の実験は同じ入力で再現し、意図したバージョン更新以外ではロックファイルを維持する。

```bash
gem_name=liquid
dir="4.1/tests/$gem_name"
```

新規なら `4.1/tests/kramdown/` を参考に `Gemfile` と `test.rb` を作る。初回は対象 gem 1件のバージョンを指定せずに解決する。ネイティブ実行で未宣言の依存が必要と判明したら、Liquid の例に沿って理由をコメントし、`group: :support` で追加する。Gemfile を修正したら対象のロックファイルも明示的に更新する。

`Minitest::Test` で代表的な操作の出力を検証する。外部サービスに依存させず、読み込みだけで済ませない。Minitest と実行処理はランナーが提供する。

## 標準環境で検証する

```bash
bundle exec ruby scripts/run_tests.rb "$gem_name"
```

既定で両環境を実行する。片方に絞る場合は `RUWACO_ENV=wasmtime-b` または `RUWACO_ENV=chromium-a` を付ける。終了コードだけで判断せず、各環境のログと `results.toml` を照合する。

- 標準実行の成功は `pass`。ゲスト失敗時にランナーが自動で行う `**/*.so` 除外で成功すれば `pack-exclude`。どちらもカスタムビルドより優先する。
- インストール、ネイティブテスト、タイムアウト、終了判定の異常は検証未完了。原因を直して再実行する。中断前の部分更新や過去の記録を今回の結果として扱わない。
- ゲストで失敗が確定したら、通常時と再試行時の最初の例外を比較する。ネイティブ拡張が原因なら、依存 gem 単体の実験に移る前に対象 gem のカスタムビルドを試す。

## カスタムビルドを検証する

標準ランナーは `build.sh` を実行しない。既存のスクリプトを確認して使う。新規なら単一拡張は Prism、複数拡張は Liquid、外部ライブラリは SQLite3 や Nokogiri の `build.sh` を参考にする。対象と依存のバージョンを標準実験に合わせる。個別のコンパイルフラグはログとヘッダーで必要性を確認する。

```bash
bash "$dir/build.sh"
```

Wasmtime のテスト結果と今回のログの `Wasm:` 行を確認し、そこに出たファイルを Chromium に渡す。古い成果物を拾わない。

```bash
bundle exec ruby scripts/check_static_chromium.rb "$gem_name" "$wasm"
```

上の `wasm` には `Wasm:` 行の絶対パスを設定する。各環境で同じテストが実行され、失敗、エラー、スキップがゼロか確認する。標準実行と除外再試行で成功せず、カスタム版で成功した環境だけを `need-build` にする。ゲスト失敗が確定し、有効な成功記録がなければ `fail` を維持する。ビルド自体の失敗とゲストの失敗を区別して報告する。

## 結果を記録する

`build.sh` を追加・修正したら標準ランナーも再実行して入力ハッシュを揃える。カスタム版で成功した環境ごとに、実測したバージョンと環境 ID を使って次を実行する。例の値をそのまま別の実験に使わない。

```bash
version=5.14.1
env_id=wasmtime-b
bundle exec ruby -e '
  require_relative "scripts/run_tests"
  dir, name, version, id = ARGV
  rows = TomlRB.load_file(File.join(dir, "results.toml")).fetch("results")
  row = rows.find { |r| r.values_at("gem", "version", "environment", "test") == [name, version, id, "test.rb"] }
  hashes = fingerprint(dir)
  abort "Check standard results and inputs" unless row && %w[fail need-build].include?(row["result"]) &&
    hashes.key?("build.sh") && row["sha256"] == hashes
  record(dir, name, version, id, "need-build")
' "$dir" "$gem_name" "$version" "$env_id"
```

```bash
bundle exec ruby scripts/generate_csv.rb
bundle exec ruby test/generate_csv_test.rb
git diff --check
git status --short
```

CSV は生成する。対象の行と入力ハッシュを確認し、他の実験の差分を混ぜない。標準ランナーは入力が一致する既存の `need-build` を維持するため、再実行でその表示が出ても今回のカスタム版の成功証明にはならない。共通ランナーを変更した場合は全 gem と `test/run_tests_test.rb`、`test/runner_test.rb` も実行する。

報告には gem のバージョン、検証した操作、環境ごとの判定、回避策、警告や未検証の範囲を含める。
