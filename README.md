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
`test`, `environment`, `result` and `notes`. A `pass` means the test exited
successfully. A `fail` means the guest reported an error or a failing exit
after the native check passed. Missing rows mean unknown. Ruwaco offers
no guarantee of gem compatibility.

- [4.1/environments.toml](4.1/environments.toml) defines the shared runtime and archive digest.
- [4.1/tests/](4.1/tests/) contains a directory per gem with its Gemfile,
  lockfile, smoke test and results.toml. Each result includes input SHA-256
  hashes. For older results, find the matching files in version control.
- [scripts/](scripts/) runs experiments and derives the CSV from TOML.

## Reproduce an experiment

Use a disposable x86_64 Linux environment without credentials. Gemfiles,
installation hooks and native tests execute arbitrary code on the host.
On Ubuntu, install build-essential, pkg-config, patch, curl, tar and
zlib1g-dev, plus Ruby 4.1.0 with development headers. Install the
[Wasmtime 30.0.2 CLI](https://github.com/bytecodealliance/wasmtime/releases/tag/v30.0.2)
on PATH. From the repository root run

```sh
gem install bundler -v 4.1.4
bundle install
bundle exec ruby scripts/run_tests.rb kramdown
bundle exec ruby scripts/run_tests.rb
```

Omit gem names for all tests. The runner downloads the
[official ruby.wasm 2.11.1 full WASI Preview 1 archive](https://github.com/ruby/ruby.wasm/releases/tag/2.11.1),
checks its digest and extracts it. Wasmtime mounts the distribution's
`usr` tree, the installed bundle, scripts and test directory. Ruby runs
with `--disable-gems` and explicit load paths from the resolved Ruby-platform
gems. This avoids rebuilding Ruby or repacking the module for each test.
Native extensions built for the host cannot run as Wasm extensions.
The experiment covers this particular loading method, including its limitations
for gems that depend on RubyGems activation.

The runner prints stage logs and rewrites results and CSV. Download,
installation, native test, timeout and ambiguous runtime errors stop the run.
Discard partial changes from interrupted runs. The ignored `.work/` directory
holds downloaded files and installed bundles. Use a fresh checkout for a clean run.

To regenerate the CSV or test its generator separately run

```sh
bundle exec ruby scripts/generate_csv.rb
bundle exec ruby test/generate_csv_test.rb
```

## Contribute

Add two files and open a pull request. CI handles Wasmtime and produces
an artifact for review. See [Contributing](CONTRIBUTING.md).

## License

The source code, test code, configuration files, and documentation of Ruwaco are licensed under the [MIT License](LICENSE).

The compatibility data, including individual experiment results (`results.toml`) and aggregated CSV files (`gems.csv`), is dedicated to the public domain under [CC0 1.0 Universal](LICENSE-DATA).

You are free to use, modify, combine, and redistribute the compatibility data, including for commercial applications and AI systems, without attribution requirements under CC0.

Third-party gems and dependencies remain subject to their respective licenses.

This policy applies across all Ruby version directories. The MIT License covers CI and build scripts and environment definitions (`environments.toml`). Third-party code and data, including material in experiment logs, retain their original licenses.
