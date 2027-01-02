# Ruwaco — Ruby Wasm Compatibility Data

Community-driven compatibility data for Ruby gems on WebAssembly, backed by reproducible experiments.

Write a Gemfile. Write a test. Leave the Wasm to us.

Every experiment counts, even when it fails.

## Read the data

The **Chromium baseline is `ruby+stdlib.wasm`** from npm.
Choose the environment that matches your deployment.

| Environment | Standard Ruby 4.1.0 runtime | Standard library |
|---|---|---|
| `chromium-b` | `@ruby/4.1-wasm-wasi@2.11.1` · `dist/ruby+stdlib.wasm` | Embedded |
| `wasmtime-b` | Official WASI Preview 1 full archive · `usr/local/bin/ruby` | Mounted from the archive |

In [environments.toml](4.1/environments.toml), `source` and `artifact` identify
the distribution, `binary` locates the executable inside it, and `stdlib`
indicates whether the standard library is embedded or mounted separately.

Start with the [Ruby 4.1 CSV](4.1/gems.csv). When assessing a Gemfile.lock,
match the gem name **and version**, then check the test and environment.
For example, the [kramdown test](4.1/tests/kramdown/test.rb) converts a Markdown
heading to HTML. Its result says nothing about other input formats.

Each UTF-8 row describes one test file. The columns are `environment`, `gem`,
`version`, `feature` and [`result`](#result-values).

The feature is the directory name in `<feature>/test.rb`. A blank feature
identifies the gem’s root `test.rb`
and covers only the operations in that file. For example, Active Support has
separate tests for [inflector](4.1/tests/activesupport/inflector/test.rb) and
[require_all](4.1/tests/activesupport/require_all/test.rb). The latter checks
`require "active_support/all"` and a string conversion. Each file runs in a
fresh native process and a fresh Wasm instance. Tests use the gem's Gemfile
and lockfile by default. A feature can supply its own pair, as in
[Kramdown syntax highlighting](4.1/tests/kramdown/syntax_highlighter/Gemfile),
which adds Rouge only for that test.
There is no aggregate result for a gem.

- [4.1/environments.toml](4.1/environments.toml) pins each runtime and its SHA-256 digest.
- [4.1/tests/](4.1/tests/) contains a directory per gem with its Gemfile,
  lockfile and one or more smoke tests. Each `test.rb` has its own adjacent
  `results.toml`. Input SHA-256 keys are relative to the gem directory. For older results, find the matching files in version control.
- [scripts/](scripts/) runs experiments and derives the CSV from TOML.

### Result values

| `result` | Meaning |
|---|---|
| `builtin` | The runtime includes the exact default gem version and the test passed without the experiment bundle. |
| `pass` | The test passed with the experiment bundle in the standard Wasm environment. |
| `pack-exclude` | The standard Wasm run failed, then passed with the gem bundle packed into Wasm using `--exclude '**/*.so'`. |
| `pack-include` | The same test passed on the standard Ruby binary after adding gems listed in the result's `include` field. |
| `need-build` | The standard Wasm run failed, but the same test passed with a custom build for that environment. |
| `fail` | The native test passed, the standard Wasm guest reported failure, and neither a successful packaging retry nor a matching successful custom build is recorded. |

After native verification, the runner checks the guest's default gem specifications
for an exact name and version match. If present, it runs the same test without
mounting the experiment bundle or adding its load paths. Only the test harness,
including Minitest, is supplied. Minitest itself is therefore ineligible for
`builtin`. For example, [strscan 3.2.1](4.1/tests/strscan/test.rb) passes this
check on both runtimes.

If the version is absent or the test reports a guest failure, the runner tries
the experiment bundle. A different version of the same default gem may give a
different result.

For example, [sqlite3](4.1/tests/sqlite3/build.sh) and
[nokogiri](4.1/tests/nokogiri/build.sh) require custom static builds.
To reproduce the Nokogiri test, run `bash 4.1/tests/nokogiri/build.sh`
after installing the prerequisites below and `xz-utils`. The test loads
RubyGems for version information. The test covers CSS selection in an HTML
string. Operations that need to duplicate file descriptors are unsupported.

For [Prism](4.1/tests/prism/build.sh), run `bash 4.1/tests/prism/build.sh` to
link the extension statically and test parsing a local variable assignment.

For [BigDecimal](4.1/tests/bigdecimal/build.sh), run `bash 4.1/tests/bigdecimal/build.sh`
to link the extension statically and check that adding 0.1 and 0.2 yields exactly 0.3.

For [Liquid](4.1/tests/liquid/build.sh), run `bash 4.1/tests/liquid/build.sh` to
link BigDecimal and StrScan and render a template with the upcase filter.
Ruby warns that `strscan.so` is already registered. The test passes in both environments.

After a failure with the experiment bundle, the runner first retries if it contains
`.so` files. It runs `rbwasm pack --exclude '**/*.so'` from `ruby_wasm` 2.11.3
and tests the resulting Wasm without mounting the original gem directory.
The bundle goes under `/bundle` on Wasmtime and `/gems` on Chromium because
the npm binary already embeds `/bundle`. Tests using the same Gemfile reuse the
packed module within each environment.
A successful retry takes precedence over a verified custom build.
For example, [parser](4.1/tests/parser/test.rb) and [racc](4.1/tests/racc/test.rb)
use Racc's Ruby implementation when the host's `racc/cparse.so` is absent.

If the test still fails and its directory contains `include/Gemfile`, the runner
tries a separate bundle with extra gems. This retry includes the original
native extensions. It checks that every original gem retains its version.
For example, [time_zone/include/Gemfile](4.1/tests/activesupport/time_zone/include/Gemfile)
adds `tzinfo-data` for Active Support's Tokyo time conversion on both runtimes.
The [tzinfo test](4.1/tests/tzinfo/test.rb) uses the same workaround.
Both run on the standard binary.

In `results.toml`, `include = ["tzinfo-data"]` names the direct additions
for `pack-include`, and `exclude = ["**/*.so"]` records the pattern for
`pack-exclude`. The additional Gemfile and its lockfile are hashed with that
test's other inputs.

The CSV reads `result` from the `results.toml` beside each test. The parent
directory identifies the feature, so the TOML rows omit the test path.
For `fail`, a reviewed `reason` can explain the underlying blocker. For
example, the [Active Support JSON result](4.1/tests/activesupport/json/results.toml)
explains the dependency on `socket`. The runner keeps a reason only when
the same version and environment fail again with identical input hashes.

For `need-build`, `build` gives the script path relative to the gem directory.
Record `need-build` only after verifying the custom build and include the
SHA-256 of `build.sh` alongside the other input hashes. The runner does
not execute custom builds. If no standard attempt passes, the runner retains `need-build`
only for the same gem, version, test and environment with unchanged inputs
and build script. A successful standard attempt replaces `need-build` with its own result.

A missing row means the outcome is unknown. Installation failures, native
test failures and timeouts stop the runner without recording a new result.
Each result applies only to the listed gem version, test and environment.

## Reproduce an experiment

Use a disposable x86_64 Linux environment without credentials. Gemfiles,
installation hooks and native tests execute arbitrary code on the host.
On Ubuntu, install build-essential, pkg-config, patch, curl, tar and
zlib1g-dev, plus Ruby 4.1.0 with development headers and a stable Rust
toolchain with Cargo to build `ruby_wasm`. Install the
[Wasmtime 30.0.2 CLI](https://github.com/bytecodealliance/wasmtime/releases/tag/v30.0.2)
on PATH. For Chromium, install Node.js 24. From the repository root run

```sh
gem install bundler -v 4.1.4
bundle install
npm ci
npx playwright install --with-deps --only-shell chromium
bundle exec ruby scripts/run_tests.rb kramdown
bundle exec ruby scripts/run_tests.rb
```

Omit gem names for all tests. Both environments run by default. To select one,
set `RUWACO_ENV=wasmtime-b` or `RUWACO_ENV=chromium-b`. For example, after
installing the browser dependencies you can run Chromium alone with

```sh
RUWACO_ENV=chromium-b bundle exec ruby scripts/run_tests.rb rack
```

Each environment uses
Minitest 6.1.0 from the root bundle. The minitest experiment uses its own
matching installation. All platforms run [the same runner](scripts/runner.rb)
with one worker and explicit `Minitest.run`. Empty suites and skips stop
verification.

For `wasmtime-b`, the runner downloads the
[official ruby.wasm 2.11.1 full WASI Preview 1 archive](https://github.com/ruby/ruby.wasm/releases/tag/2.11.1),
checks its digest and extracts it. Wasmtime mounts the distribution's
`usr` tree, the installed bundle, scripts and test directory. Ruby runs
with `--disable-gems` and explicit load paths from the resolved Ruby-platform
gems. This avoids rebuilding Ruby or repacking the module for each test.
Native extensions built for the host cannot run as Wasm extensions.
The experiment covers this particular loading method, including its limitations
for gems that depend on RubyGems activation.

In `chromium-b`, the runner verifies the SHA-256 of the npm binary.
Playwright starts Chromium Headless Shell and loads `ruby+stdlib.wasm`
through RubyVM from `@ruby/wasm-wasi` with `@bjorn3/browser_wasi_shim`.
Only the resolved gem require paths, Minitest, scripts and test directory
are supplied separately. Each run starts with a fresh in-memory filesystem.
Only `builtin` confirms the tested operation works without the experiment bundle. DOM integration and persistent storage are outside the test.

Custom builds replace the baseline binary. They run as WASI commands in
the same browser with the same WASI shim and guest test.

To verify a static build in Chromium, first run the test's `build.sh` and use
the path printed after `Wasm:` for that gem.

```sh
bundle exec ruby scripts/check_static_chromium.rb sqlite3 /path/to/sqlite3/ruby.wasm
bundle exec ruby scripts/check_static_chromium.rb nokogiri /path/to/nokogiri/ruby.wasm
bundle exec ruby scripts/check_static_chromium.rb prism /path/to/prism/ruby.wasm
bundle exec ruby scripts/check_static_chromium.rb bigdecimal /path/to/bigdecimal/ruby.wasm
bundle exec ruby scripts/check_static_chromium.rb liquid /path/to/liquid/ruby.wasm
```

The Chromium check defaults to the root `test.rb`. To check one feature, pass
its relative test path as the third argument, for example
`bundle exec ruby scripts/check_static_chromium.rb activesupport /path/to/ruby.wasm number_helper/test.rb`.
Review each file separately before recording a custom result. The additional
SQLite file persistence checks run only in Wasmtime.

For Active Support, `bash 4.1/tests/activesupport/number_helper/build.sh`
links BigDecimal and runs only `number_helper/test.rb`. Ruby warns that the
JSON parser and generator are already registered. For `time_zone`, adding
`tzinfo-data` alone suffices on the standard binary.

The first install creates a missing experiment Gemfile.lock. Subsequent
installs and all `bundle exec` steps use frozen mode so Bundler preserves
the lockfile used to verify `need-build`. If you change a Gemfile, update
its lockfile explicitly before rerunning the experiment.

The runner prints stage logs and rewrites results and CSV. Download,
installation, native test, timeout and ambiguous runtime errors stop the run.
Discard partial changes from interrupted runs. The ignored `.work/` directory
holds downloaded files and installed bundles. Use a fresh checkout for a clean run.

To check guest exit reporting in both environments, run `bundle exec ruby test/runner_test.rb`.
To regenerate the CSV or test its generator separately run

```sh
bundle exec ruby scripts/generate_csv.rb
bundle exec ruby test/generate_csv_test.rb
```

## Contribute

Open a pull request with a Gemfile and one or more tests. CI runs Wasmtime
and Chromium and produces an artifact for review. See [Contributing](CONTRIBUTING.md).

## License

The source code, test code, configuration files, and documentation of Ruwaco are licensed under the [MIT License](LICENSE).

The compatibility data, including individual experiment results (`results.toml`) and aggregated CSV files (`gems.csv`), is dedicated to the public domain under [CC0 1.0 Universal](LICENSE-DATA).

You are free to use, modify, combine, and redistribute the compatibility data, including for commercial applications and AI systems, without attribution requirements under CC0.

Third-party gems and dependencies remain subject to their respective licenses.

This policy applies across all Ruby version directories. The MIT License covers CI and build scripts and environment definitions (`environments.toml`). Third-party code and data, including material in experiment logs, retain their original licenses.
