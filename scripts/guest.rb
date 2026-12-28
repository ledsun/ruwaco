raise "unexpected Ruby" unless RUBY_VERSION == ARGV.shift && RUBY_PLATFORM == "wasm32-wasi"

require_relative "runner"

unless Runner.run("/test/test.rb")
  $stdout.flush # The host checks the last line of merged stdout and stderr.
  warn "RUWACO_EXIT=1"
  exit 1
end
