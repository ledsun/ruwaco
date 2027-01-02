# Contributing to Ruwaco

Pick a gem published on RubyGems.org. Create `4.1/tests/<gem-name>/`
using the exact gem name. Submit a Gemfile and one or more test files.

## Gemfile

Specify one target gem. Leave its version open for the first resolution
so Bundler selects a stable release compatible with the host Ruby.

```ruby
source "https://rubygems.org"

gem "kramdown"
```

If the target requires an undeclared dependency on native Ruby, add it with
`group: :support` and explain why in a comment. See the [Liquid Gemfile](4.1/tests/liquid/Gemfile).

## Test files

Use `test.rb` in the gem directory for a default smoke test. To report
individual features, create one directory per feature, for example
`inflector/test.rb` and `require_all/test.rb`. Use letters (A–Z, a–z), digits,
underscores and hyphens in feature names. A suite of named features can
omit the root `test.rb`. Each file runs independently with the gem's
shared Gemfile and lockfile.

The CSV uses the directory name as `feature` and leaves it blank for the
root `test.rb`. Each test directory contains its own generated `results.toml`.
Features share the gem's Gemfile and lockfile by default. If a feature needs
an optional dependency on both native Ruby and Wasm, put a self-contained
`Gemfile` and `Gemfile.lock` beside its `test.rb`. Declare the same target gem
and add the optional dependency to the support group. See
[Kramdown syntax highlighting](4.1/tests/kramdown/syntax_highlighter/Gemfile).
The runner installs this bundle separately. Use `include/Gemfile` for a
Wasm-only retry.

A custom `build.sh` belongs beside the `test.rb` it verifies.
For custom builds, pin `gem "ruby_wasm", "= 2.11.3"` in the build Gemfile.

Exercise a representative operation and check the output.
Keep the test short, deterministic and independent of external services.
Define a Minitest::Test subclass with at least one test method. The runner
loads Minitest and runs the suite on both platforms. Leave Minitest out of
the experiment Gemfile and omit `minitest/autorun`. Empty suites and skipped
tests stop verification. Loading the gem alone is insufficient.

```ruby
require "kramdown"

class KramdownTest < Minitest::Test
  def test_heading
    html = Kramdown::Document.new("# Hello").to_html
    assert_includes html, "<h1"
  end
end
```

Open a pull request. No local Wasm setup or hand-edited results are needed.
If native Ruby fails, check the test and dependencies in the job log.
For an exact default gem version match, the runner first tries the test without
the experiment bundle and records `builtin` on success. Otherwise it tests the
installed bundle. A failure specific to Wasm is a useful contribution.
If the bundle contains `.so` files, the runner retries a guest failure with
the Wasm produced by `rbwasm pack --exclude '**/*.so'`. It records
`pack-exclude` when that retry passes.

## Additional gems for Wasm

When native Ruby passes but Wasm needs extra gems, put `include/Gemfile`
next to the affected `test.rb`. Start by loading the gem's shared Gemfile,
then declare the additions as ordinary dependencies.

| Test | Extra bundle | First line of the extra Gemfile |
|---|---|---|
| `tzinfo/test.rb` | `tzinfo/include/Gemfile` | `eval_gemfile "../Gemfile"` |
| `activesupport/time_zone/test.rb` | `activesupport/time_zone/include/Gemfile` | `eval_gemfile "../../Gemfile"` |

Both examples add `gem "tzinfo-data"`. After the standard and applicable
exclusion attempts fail, the runner compares direct dependencies, checks
that the original versions are unchanged and records `pack-include` on
success. To seed the new lockfile, run the following in the gem directory
(adjust the path for the test).

```sh
cp Gemfile.lock time_zone/include/Gemfile.lock
BUNDLE_GEMFILE=time_zone/include/Gemfile BUNDLE_FORCE_RUBY_PLATFORM=true bundle lock
```

## Maintainer review

For a confirmed failure, add a short `reason` to the affected `[[results]]`
entry after investigating the underlying dependency or unsupported operation.
Recheck the explanation after input changes. The runner drops it when the
inputs change or the test passes. For a verified custom success, record
`need-build` with the script path in `build`. Input hashes and script paths
are relative to the gem directory.

Pull requests run changed gem directories. New environment IDs run all
gems in that environment. Shared runner changes rerun the suite.
CSV generation always runs. Use **Verify → Run workflow** for a full run.

Review the logs and the `experiments` artifact as untrusted input.
Compare its lockfiles, input hashes and results with the reviewed source.
Reproduce questionable results in an isolated checkout. Apply only reviewed
Gemfile.lock, results.toml and gems.csv changes. CI has read-only repository
access and does not commit artifacts.

Keep environment IDs immutable. Add a new table when execution conditions
change. Preserve existing lockfiles for reruns. When intentionally testing
a new release, update the target lockfile in a separate reviewed change and
retain the previous inputs in Git history. The runner replaces only the
same gem, version, test and environment tuple. Review any changes to that
tuple's input hashes before accepting a rerun.

## Licensing of Contributions

By contributing to Ruwaco, you agree that:

- Contributions to source code, test code, configuration files, and documentation are licensed under the MIT License.
- Contributions to compatibility data and experiment results are made available under CC0 1.0 Universal.
- You have the necessary rights to submit your contributions under these terms.

Do not submit third-party code or data unless its license permits inclusion under the applicable terms.
