# sqlite3 2.12.0 と Ruby 4.1.0 の WASI 検証

## 条件と調査

- [wasmtime-a](../../environments.toml) と同じ x86_64 Linux、Ruby 4.1.0、Bundler 4.1.4、ruby_wasm 2.11.1、wasm32-unknown-wasip1、full、Wasmtime 30.0.2。RubyGems の ruby platform 版 sqlite3 2.12.0 と mini_portile2 2.8.9 を使用。
- [ruby.wasm の案内](https://ruby.github.io/ruby.wasm/)と [2.11.1 の実装](https://github.com/ruby/ruby.wasm/blob/2.11.1/lib/ruby_wasm/packager/core.rb)を照合。通常の rbwasm は Bundler から拡張を取り出し、[クロスビルド用の rbconfig と mkmf](https://github.com/ruby/ruby.wasm/blob/2.11.1/lib/ruby_wasm/build/product/crossruby.rb) で extconf.rb を実行し、make static の成果物を Ruby にリンクする。RUBY_WASM_EXPERIMENTAL_DYNAMIC_LINKING は Component Model を使う実験的な別経路で、今回は未検証。
- [sqlite3-ruby](https://github.com/sparklemotion/sqlite3-ruby) の公開 gem 内の ext/sqlite3/extconf.rb は既定で mini_portile2 経由で同梱ソースを configure する。--with-sqlite-cflags はこのビルド用。--enable-system-libraries では外部ライブラリを探索する。
- [SQLite Amalgamation](https://sqlite.org/amalgamation.html) の sqlite3.c は単一の翻訳単位として [WASI SDK](https://github.com/WebAssembly/wasi-sdk) の clang でコンパイルできる構成。3.55.0 の sqlite3.c 11834 行付近で __wasi__ の場合に [SQLITE_THREADSAFE=0 と SQLITE_OMIT_LOAD_EXTENSION](https://sqlite.org/compile.html) を既定で定義する。ミューテックスと実行時の拡張ロードが無効になる。既定 VFS は unix-dotfile。
- [Ruby Next Playground の事例](https://evilmartians.com/chronicles/first-steps-with-ruby-wasm-or-building-ruby-next-playground)には sqlite3 のコンパイルが難しかったとの記述がある。[Wasmify Rails](https://github.com/palkan/wasmify-rails) の SQLite Wasm アダプターは今回の gem の静的リンクとは経路が異なる。

## 1. 標準構成 — fail

リポジトリ直下で `bundle exec ruby scripts/run_tests.rb sqlite3` を再実行。既存キャッシュありで全体 3.848 秒。ホストでは成功。ゲストでは test.rb の先頭で次の順に失敗し、SQL に到達しなかった。

```text
sqlite3.rb:4: cannot load such file -- sqlite3/4.1/sqlite3_native (LoadError)
sqlite3.rb:6: false() function is unimplemented on this machine (NotImplementedError)
RUWACO_EXIT=1
```

標準ランナーは配布済み Ruby にホストでインストールした gem の require パスだけを渡す。バージョン付きの名前から sqlite3/sqlite3_native にフォールバックしても、WASI 用の拡張が組み込まれていない。

## 2. 公式の静的ビルド — extconf で失敗

リポジトリ直下から次を実行した。WASI SDK 24.0 は rbwasm が使う公式配布物を先に取得し、build/toolchain にキャッシュした。以下の実験コマンドは同じ作業ディレクトリでの続き。

```bash
mkdir -p .work/probe
cp 4.1/tests/sqlite3/Gemfile{,.lock} .work/probe/
cd .work/probe
echo 'gem "ruby_wasm", "= 2.11.1"' >> Gemfile
export BUNDLE_FORCE_RUBY_PLATFORM=true
bundle install
bundle exec rbwasm build --ruby-version 4.1 -o ruby.wasm
```

395.065 秒後に `extconf.rb:154: cannot load such file -- mini_portile2 (LoadError)`。静的ビルドの do_legacy_extconf は別途作ったホスト Ruby に --disable=gems を渡し、RUBYOPT を空にする。Bundler のインストールだけでは mini_portile2 が見えなかった。

## 3. 同梱 SQLite のビルド

```bash
RUBYLIB="$(bundle info --path mini_portile2)/lib" \
  bundle exec rbwasm build --ruby-version 4.1 -o ruby.wasm
```

読み込みは解消。81.834 秒で失敗。configure は pthread を検出せず、ライブラリのアーカイブ生成後に CLI の shell.c で停止した。以下は compile.log の抜粋。

```text
signal.h:2:2: error: "wasm lacks signal support; ..."
resource.h:2:2: error: WASI lacks process-associated clocks; ...
shell.c:27935:5: error: call to undeclared function 'getrusage'
make: *** [Makefile:246: sqlite3] Error 1
```

CLI はテストに不要なので、同じ gem の ports/archives にある sqlite-autoconf-3550000.tar.gz を使い、ライブラリだけを別に作った。展開には標準検証でインストールした同一バージョンのアーカイブを使用。次は同内容の bundle 側から展開するコマンド。

```bash
tar xf "$(bundle info --path sqlite3)/ports/archives/sqlite-autoconf-3550000.tar.gz" sqlite-autoconf-3550000/sqlite3.{c,h}
sdk=$PWD/build/toolchain/wasi-sdk-24.0
mkdir -p sqlite/{include,lib}
cp sqlite-autoconf-3550000/sqlite3.h sqlite/include/
"$sdk/bin/clang" -c sqlite-autoconf-3550000/sqlite3.c -o sqlite/sqlite3.o
"$sdk/bin/llvm-ar" rcs sqlite/lib/libsqlite3.a sqlite/sqlite3.o
export CONFIGURE_ARGS="--enable-system-libraries --with-sqlite3-dir=$PWD/sqlite"
export PKG_CONFIG_LIBDIR=$PWD/sqlite/lib/pkgconfig
bundle exec rbwasm build --ruby-version 4.1 -o ruby.wasm
```

clang は 3.346 秒で成功。ホストの pkg-config 情報を除外し、mkmf に専用の prefix を渡した。RUBYLIB は以降不要。1.735 秒で `checking for sqlite3.h... yes` の後に `Could not find sqlite3.`。mkmf.log の原因は `wasm-ld: error: unable to find library -lruby-static`。Ruby の configure 直後は rbconfig.rb があってもライブラリがまだない。

## 4–5. リンク順の調整とパッチの要否

```bash
ext=$(echo build/wasm*/ruby*-ext/sqlite3-2.12.0/ext/sqlite3)
core=${ext%%-ext/*}
make -C "$core" -j8 libruby-static.a
ln -s "$PWD/$core/libruby-static.a" sqlite/lib/
printf '%s\n' "$PWD/$ext/sqlite3_native.a" "$PWD/sqlite/lib/libsqlite3.a" > "$ext/link.filelist"
bundle exec rbwasm build --ruby-version 4.1 -o ruby.wasm
```

Ruby のアーカイブ作成に 44.391 秒。これを検索先に置くと sqlite3_libversion_number と rb_proc_arity 等のリンク検査に成功した。最終リンクでは rbwasm の既定の列挙対象が拡張のビルドディレクトリ内の *.a に限られるため、外部の libsqlite3.a も link.filelist に明記した。独自の -D、ソースへのパッチ、CLI 用のエミュレーション追加は行っていない。gem 既定の FTS5 等の追加設定は引き継いでいない。代替手順すべての比較や各指定を個別に外す試験はしていない。

## 実行結果

標準構成の判定と静的ビルドの検証を合わせて **need-build** とした。手動ビルドの最終 rbwasm は 745.846 秒（準備済みの状態から、別ビルドと並行）。生成物は 88,575,924 bytes。実行時表示は Ruby 4.1.0 revision 149c31e378 [wasm32-wasi]、sqlite3 2.12.0、SQLite 3.55.0。初回のクエリは 25.362 秒、再実行は 0.707 秒。追加検査は各回約 0.7–0.8 秒で、当時の users.db は 8,192 bytes だった。

動作の期待値は [test.rb](test.rb) に記載した。WAL、並行アクセス、スレッド、動的拡張ロード、障害時の耐久性、FTS5、gem 全体のテストスイートは未検証。

### 再現方法

リポジトリ直下で `bundle install` 後に `4.1/tests/sqlite3/build.sh` を実行する。毎回 `.work/sqlite3-wasi.XXXXXXXX` に新規ビルドする。最初のゲストには `/data` を公開しない。その後、同じ作業ディレクトリの `data` を `/data` として公開し、書き込みと再オープンを別々の Wasmtime プロセスで検証する。ゲストの `/bundle/setup.rb` は rbwasm が埋め込んだ require パスを設定する。

ソースの Gemfile と lock は変更しない。ruby_wasm の内部 API に依存するので更新時には手順の再確認が必要。スクリプト作成中に FileUtils の NameError と Build#openssl の NoMethodError を確認し、fileutils の明示ロードと OpenSSLProduct の生成で修正した。

## GitHub Actions への導入判断

- ローカルは Linux x86_64、8 論理 CPU、メモリ約 15 GiB。GCC 13.3.0、GNU Make 4.3、Rust/Cargo（rustc 1.94.0）、logger 1.7.0。ruby_wasm 2.11.1 が選ぶ WASI SDK 24.0（clang 18.1.2、llvm-ar）、Binaryen 108、wasi-vfs 0.6.2、libyaml 0.2.5、zlib 1.3.1、OpenSSL 3.2.0 を使用。ホストの Ruby 開発環境、libclang、pkg-config、Perl、curl、tar、unzip 等が必要。ホストツールのバージョンは実測値で、スクリプトからシステムにはインストールしない。Ruby はユーザー権限で gem をインストールできるものを使う。
- 初回 bundle install はログの生成から最終更新まで約 315 秒。RubyGems、Cargo の依存取得、Ruby 配布サイト、GitHub Releases、OpenSSL、jsDelivr へのネットワーク接続を見込む。ruby_wasm の libyaml 手順は gcc@master の config.guess / config.sub も取得するため、全入力のバイト単位の固定には別途ミラーやハッシュ検証が必要。
- [標準 Linux ランナーの仕様](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)から、公開リポジトリの x64 Ubuntu（4 CPU、16 GB RAM、14 GB SSD）で試す余地がある。Actions 上では未実行。ビルド制限時間はテストの 180 秒と分ける。作業領域を毎回残すため、繰り返し実行時の空き容量に注意。
- gem、Cargo、SDK・Binaryen のアーカイブ、Ruby ソースをキャッシュ候補とする。中間ファイルには絶対パスが入る。完成 Wasm のキーにはホスト、ターゲット、Ruby、ruby_wasm、SDK、依存 lock、ビルドスクリプトとオプションを含める。標準・追加ビルドの結果、失敗段階、実行ログ、成果物のハッシュを分け、同じテストの成功を集約条件にする。
- build.sh、extconf.rb、Cargo のビルド処理はホストで任意のコードを実行できる。外部 PR は使い捨てランナーで secrets なし、トークンは最小権限、資格情報の永続化なしで実行し、信頼済みジョブのキャッシュや配布成果物と分離する。[GitHub のセキュリティ指針](https://docs.github.com/en/actions/reference/security/secure-use)に従い、pull_request_target の権限で外部 PR のコードを実行しない。

### build.sh の再現実測

ホスト gem はインストール済み、作業ディレクトリは空の状態で `time 4.1/tests/sqlite3/build.sh` を実行。前半は手動ビルドと並行したため、専有時や CI の時間とは異なる。

| 対象 | 実測 |
|---|---|
| 取得・準備・ビルド等（全体から既存テストを引いた値） | 23 分 26.435 秒 |
| Wasmtime で既存テストを初回実行 | 22.066 秒、成功 |
| スクリプト全体 | 23 分 48.501 秒 |
| 完了時の作業ディレクトリ | 2.9 GiB（ホスト gem、Cargo、外部キャッシュ、ビルド中の一時領域を除く） |
| ruby.wasm | 88,577,360 bytes |

生成時刻 2026-12-28 18:07:49 JST、SHA-256 は `3d138f7bdf81332caffb83de1f440cb9e5284db4037eeb29e5f450642a6fe7c4`。

### wasmtime-b での再検証

標準構成では引き続き sqlite3 の読み込みで失敗した。上記の SHA-256 と一致する静的ビルド済み ruby.wasm を再利用し、[build.sh](build.sh) のゲスト実行部分を Minitest 6.1.0 で再実行した。再コンパイルは行っていない。
