raise "unexpected Ruby" unless RUBY_VERSION == ARGV.shift && RUBY_PLATFORM == "wasm32-wasi"

begin
  load "/test/test.rb"
rescue SystemExit => error
  raise if error.success?
  warn "test exited with #{error.status}"
  warn "RUWACO_EXIT=1"
  exit 1
rescue StandardError, ScriptError => error
  warn error.full_message
  warn "RUWACO_EXIT=1"
  exit 1
end
