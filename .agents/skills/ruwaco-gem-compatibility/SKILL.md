---
name: ruwaco-gem-compatibility
description: Verify or reproduce Ruby gem compatibility in Ruwaco on Wasmtime and Chromium. Check builtin availability, test bundles and custom builds, and record results in results.toml and gems.csv.
---

# Verify Ruby gem compatibility in Ruwaco

Work from the repository root. For recommendations or lookups, inspect `4.1/gems.csv` and the relevant tests. Identify the exact versions, environments and operations covered. Run experiments when requested.

## Prepare the experiment

Check `git status --short`, then read `README.md`, `CONTRIBUTING.md` and `4.1/environments.toml`. Use a disposable Linux x86_64 environment without credentials. Gemfiles, installation hooks and native tests execute host code.

Set the exact RubyGems name and test path together. The examples use Liquid. For a named feature, use e.g. `gem_name=activesupport` and `test_file=number_helper/test.rb`. Keep the same pair through verification and recording.

```bash
gem_name=liquid
test_file=test.rb
dir="4.1/tests/$gem_name"
test_dir="$dir/$(dirname "$test_file")"
```

Preserve existing inputs and lockfiles for reruns. For a new experiment, follow `4.1/tests/kramdown/`. Declare one target gem without a version constraint for initial resolution. If native execution reveals an undeclared dependency, explain it in a Gemfile comment and add it with `group: :support` as in Liquid. Update the experiment lockfile explicitly after changing the Gemfile.

Write a deterministic `Minitest::Test` that checks the output of a representative operation without external services. The runner supplies Minitest and runs the suite. Omit `minitest/autorun`.

Use a root `test.rb` for a default smoke test (blank CSV feature) or independent feature directories such as `inflector/test.rb` (feature `inflector`). A named suite can omit the root test. Each test has its own adjacent `results.toml` and optional `build.sh`. Hash keys and the `build` path are relative to the gem directory.

## Run the standard checks

```bash
bundle exec ruby scripts/run_tests.rb "$gem_name"
```

The standard command runs every test in the gem on both environments. The `test_file` variable selects the test for the custom build and recording steps. Prefix the command with `RUWACO_ENV=wasmtime-b` or `RUWACO_ENV=chromium-b` to select one. Compare each guest log with `results.toml`. The command can succeed even when a guest reports failure.

After native success, apply the following checks in order for each test and environment. Stop at the first successful result.

1. **`builtin`** — The guest's default specifications must contain the exact gem name and resolved version. Check the inventory from `scripts/default_gems.rb` and confirm the same test passed without mounting the experiment bundle or adding its load paths. The harness supplies Minitest, so Minitest itself is ineligible.
2. **`pass`** — If the default spec is absent, the version differs, or the bundle-free test reports failure, the runner tests the installed bundle. Record `pass` if it succeeds.
3. **`pack-exclude`** — After a bundled guest failure, the runner uses `rbwasm pack --exclude '**/*.so'` when shared objects are present and retries with the packed Wasm without mounting the original bundle. A successful retry establishes `pack-exclude`.
4. **`pack-include`** — When extra gems are needed only on Wasm, create `include/Gemfile` relative to the directory containing `test.rb`. Use `eval_gemfile "../Gemfile"` for a root test or `eval_gemfile "../../Gemfile"` for a named feature. Declare additions normally. The runner compares direct dependencies, verifies the baseline versions and retries with the original extensions. Check `include` for the added names or `exclude` for the successful exclusion pattern.
5. **`need-build`** — Verify the same test with a custom build after standard attempts fail. Record this only in environments where the custom build succeeds.
6. **`fail`** — Keep this result for a confirmed guest failure with no successful retry or matching verified custom build. Document a confirmed blocker in the affected row’s `reason` field. The runner retains the reason only for repeated failures with matching inputs, version and environment. Recheck it after changes.

`builtin` means the standard distribution supplies the gem. Wasmtime mounts the official archive's `/usr` tree. Chromium uses the npm package's `dist/ruby+stdlib.wasm`. Both qualify. For example, `strscan` 3.2.1 passes without the experiment bundle on both. A matching gemspec alone is insufficient.

Treat installation failures, native failures, timeouts and ambiguous exits as incomplete runs. Diagnose and rerun them. Exclude partial updates and stale results from the report.

## Verify a custom build

Compare the first exceptions before and after excluding shared objects. If a native extension blocks the test, try a custom build for the target before starting separate dependency experiments.

The standard runner does not execute `build.sh`. Review the existing script or use Prism as a template for one extension, Liquid for multiple extensions, and SQLite3 or Nokogiri for external libraries. Match the resolved versions. Check logs and headers before adding compiler flags.

```bash
bash "$test_dir/build.sh"
```

Check the Wasmtime result. Set `wasm` to the absolute path printed on this run's `Wasm:` line and use that exact file in Chromium.

```bash
bundle exec ruby scripts/check_static_chromium.rb "$gem_name" "$wasm" "$test_file"
```

Confirm each guest ran the same nonempty test suite with zero failures, errors and skips. Report build failures separately from guest failures.

## Record and verify results

The standard runner records `builtin`, `pass`, `pack-exclude`, `pack-include` and `fail` automatically. It can retain an earlier `need-build` when all input hashes match. Verify current custom success from the build and guest logs.

After adding or changing `build.sh`, rerun the standard checks to refresh hashes. Use the following command only for verified custom successes, once per environment and test file. Replace the example version and environment ID with the measured values.

```bash
version=5.14.1
env_id=wasmtime-b
bundle exec ruby -e '
  require_relative "scripts/run_tests"
  dir, name, version, id, test = ARGV
  abort "Unknown test" unless test_files(dir).include?(test)
  rows = TomlRB.load_file(File.join(dir, test_path(test, "results.toml"))).fetch("results")
  row = rows.find { |r| r.values_at("gem", "version", "environment") == [name, version, id] }
  hashes = fingerprint(dir, test)
  abort "Check standard results and inputs" unless row && %w[fail need-build].include?(row["result"]) &&
    hashes.key?(test_path(test, "build.sh")) && row["sha256"] == hashes
  record(dir, name, version, id, "need-build", test)
' "$dir" "$gem_name" "$version" "$env_id" "$test_file"
```

Regenerate the CSV and review the affected rows and input hashes. Keep unrelated changes separate.

```bash
bundle exec ruby scripts/generate_csv.rb
bundle exec ruby test/generate_csv_test.rb
git diff --check
git status --short
```

If the shared runner changed, run all gems with `bundle exec ruby scripts/run_tests.rb`, plus `bundle exec ruby test/run_tests_test.rb` and `bundle exec ruby test/runner_test.rb`.

Report the version, operation tested, result per environment, required workarounds, warnings and untested scope.
