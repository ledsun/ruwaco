raise "unexpected Ruby" unless RUBY_VERSION == ARGV.shift && RUBY_PLATFORM == "wasm32-wasi"

# A bundled native extension (e.g. stringio) can shadow a Minitest dependency.
begin
  require_relative "runner"
rescue NotImplementedError => error
  warn error.full_message
  $stdout.flush
  warn "RUWACO_BOOT_ERROR=1"
  exit 1
end

unless Runner.run("/test/#{ARGV.shift || "test.rb"}")
  $stdout.flush # The host checks the last line of merged stdout and stderr.
  warn "RUWACO_EXIT=1"
  exit 1
end
