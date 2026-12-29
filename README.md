# Ruwaco — Ruby Wasm Compatibility Data

Community-driven compatibility data for Ruby gems on WebAssembly, backed by reproducible experiments.

Write a Gemfile. Write a test. Leave the Wasm to us.

Every experiment counts, even when it fails.

## Read the data

Start with the [Ruby 4.1 CSV](4.1/gems.csv). When assessing a Gemfile.lock,
match the gem name **and version**, then check the test and environment.
For example, the [kramdown test](4.1/tests/kramdown/test.rb) converts a Markdown
heading to HTML. Its result says nothing about other input formats.

Each UTF-8 row describes one experiment. The columns are `gem`, `version`,
`environment` and [`result`](#result-values).

- [4.1/environments.toml](4.1/environments.toml) defines the shared runtime and archive digest.
- [4.1/tests/](4.1/tests/) contains a directory per gem with its Gemfile,
  lockfile, smoke test and results.toml. Each result includes input SHA-256
  hashes. For older results, find the matching files in version control.
- [scripts/](scripts/) runs experiments and derives the CSV from TOML.

### Result values

| `result` | Meaning |
|---|---|
| `pass` | The test passed on native Ruby and in the standard Wasm environment. |
| `pack-exclude` | The standard Wasm run failed, then passed with the same Ruby binary after excluding `**/*.so` from the gem bundle. |
| `need-build` | The standard Wasm run failed, but the same test passed with a custom build for that environment. |
| `fail` | The native test passed, the standard Wasm guest reported failure, and neither a successful exclusion retry nor a matching successful custom build is recorded. |

For example, [sqlite3](4.1/tests/sqlite3/build.sh) and
[nokogiri](4.1/tests/nokogiri/build.sh) require custom static builds.
To reproduce the Nokogiri test, run `bash 4.1/tests/nokogiri/build.sh`
after installing the prerequisites below and `xz-utils`. The script loads
RubyGems for version information. The test covers CSS selection in an HTML
string. Operations that need to duplicate file descriptors are unsupported.

For [Prism](4.1/tests/prism/build.sh), run `bash 4.1/tests/prism/build.sh` to
link the extension statically and test parsing a local variable assignment.

After a guest failure, the runner retries once if the bundle contains
`.so` files. It removes them from a temporary copy before mounting the bundle.
This simulates excluding files during packaging. No `rbwasm pack` flag is
required. A successful retry takes precedence over a verified custom build.
For example, [parser](4.1/tests/parser/test.rb) and [racc](4.1/tests/racc/test.rb)
use Racc's Ruby implementation when the host's `racc/cparse.so` is absent.

Both tests also work with a statically linked `racc/cparse`. To reproduce
that alternative, run `bash 4.1/tests/parser/build.sh` for parser.
Reuse the printed Wasm path to test Racc's grammar and token parsing in Wasmtime.

```sh
wasmtime --dir 4.1/tests/racc::/test --dir scripts::/scripts \
  --dir "$(bundle info --path minitest)/lib::/minitest" /path/to/ruby.wasm \
  --disable-gems -I/minitest -r/bundle/setup.rb /scripts/guest.rb 4.1.0
```

The CSV copies `result` directly from each gem's `results.toml`.
Record `need-build` only after verifying the custom build and include the
SHA-256 of `build.sh` alongside the other input hashes. The runner does
not execute custom builds. If neither run passes, the runner retains `need-build`
only for the same gem, version, test and environment with unchanged inputs
and build script. A successful standard rerun records `pass`.

A missing row means the outcome is unknown. Installation failures, native
test failures and timeouts stop the runner without recording a new result.
Each result applies only to the listed gem version, test and environment.

## Reproduce an experiment

Use a disposable x86_64 Linux environment without credentials. Gemfiles,
installation hooks and native tests execute arbitrary code on the host.
On Ubuntu, install build-essential, pkg-config, patch, curl, tar and
zlib1g-dev, plus Ruby 4.1.0 with development headers. Install the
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
set `RUWACO_ENV=wasmtime-b` or `RUWACO_ENV=chromium-a`. For example, after
installing the browser dependencies you can run Chromium alone with

```sh
RUWACO_ENV=chromium-a bundle exec ruby scripts/run_tests.rb rack
```

Each environment uses
Minitest 6.1.0 from the root bundle. The minitest experiment uses its own
matching installation. All platforms run [the same runner](scripts/runner.rb)
with one worker and explicit `Minitest.run`. Empty suites and skips stop
verification.

The runner downloads the
[official ruby.wasm 2.11.1 full WASI Preview 1 archive](https://github.com/ruby/ruby.wasm/releases/tag/2.11.1),
checks its digest and extracts it. Wasmtime mounts the distribution's
`usr` tree, the installed bundle, scripts and test directory. Ruby runs
with `--disable-gems` and explicit load paths from the resolved Ruby-platform
gems. This avoids rebuilding Ruby or repacking the module for each test.
Native extensions built for the host cannot run as Wasm extensions.
The experiment covers this particular loading method, including its limitations
for gems that depend on RubyGems activation.

In `chromium-a`, Playwright starts Chromium Headless Shell. The page runs
the same Ruby binary with `@bjorn3/browser_wasi_shim`. Its in-memory filesystem
contains the Ruby library tree, resolved gem require paths, Minitest, scripts
and test directory. Only regular files and directories are copied. Each run
starts fresh. DOM integration and persistent browser storage are outside the
scope of these tests.

To verify a static build in Chromium, first run the gem's `build.sh` and use
the path printed after `Wasm:` for that gem.

```sh
bundle exec ruby scripts/check_static_chromium.rb sqlite3 /path/to/sqlite3/ruby.wasm
bundle exec ruby scripts/check_static_chromium.rb nokogiri /path/to/nokogiri/ruby.wasm
bundle exec ruby scripts/check_static_chromium.rb prism /path/to/prism/ruby.wasm
bundle exec ruby scripts/check_static_chromium.rb parser /path/to/parser/ruby.wasm
bundle exec ruby scripts/check_static_chromium.rb racc /path/to/parser/ruby.wasm
```

This check runs the same guest test and leaves result recording to the
reviewer. The additional SQLite file persistence checks run only in Wasmtime.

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

Add two files and open a pull request. CI runs Wasmtime and Chromium and produces
an artifact for review. See [Contributing](CONTRIBUTING.md).

## License

The source code, test code, configuration files, and documentation of Ruwaco are licensed under the [MIT License](LICENSE).

The compatibility data, including individual experiment results (`results.toml`) and aggregated CSV files (`gems.csv`), is dedicated to the public domain under [CC0 1.0 Universal](LICENSE-DATA).

You are free to use, modify, combine, and redistribute the compatibility data, including for commercial applications and AI systems, without attribution requirements under CC0.

Third-party gems and dependencies remain subject to their respective licenses.

This policy applies across all Ruby version directories. The MIT License covers CI and build scripts and environment definitions (`environments.toml`). Third-party code and data, including material in experiment logs, retain their original licenses.
