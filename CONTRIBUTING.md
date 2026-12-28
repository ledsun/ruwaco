# Contributing to Ruwaco

Pick a gem published on RubyGems.org. Create `4.1/tests/<gem-name>/`
using the exact gem name. Submit just two files.

## Gemfile

Use one direct dependency. Leave its version open for the first resolution
so Bundler selects a stable release compatible with the host Ruby.

```ruby
source "https://rubygems.org"

gem "kramdown"
```

## test.rb

Exercise a representative operation and check the output.
Keep the test short, deterministic and independent of external services.
Raise on unexpected output. Loading the gem alone is insufficient.

```ruby
require "kramdown"

html = Kramdown::Document.new("# Hello").to_html
raise "HTML conversion failed" unless html.include?("<h1")
```

Open a pull request. No local Wasm setup or hand-edited results are needed.
If native Ruby fails, check the test and dependencies in the job log.
A failure specific to Wasm is a useful contribution.

## Maintainer review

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
