ENV["MT_CPU"] = "1"
require "minitest"

module Runner
  # Use Minitest's existing summary to reject empty or incomplete runs.
  def self.minitest_plugin_init(_options)
    @summary = Minitest.reporter.reporters.grep(Minitest::SummaryReporter).fetch(0)
  end

  def self.run(path)
    begin
      load path
    rescue StandardError, ScriptError => error
      warn error.full_message
      return false
    end

    abort "Remove minitest/autorun from #{path}" if Minitest.installed_at_exit?
    Minitest.extensions << self
    passed = Minitest.run
    abort "No tests ran" if @summary.count.zero?
    abort "Skipped tests cannot establish compatibility" unless @summary.skips.zero?
    passed
  rescue SystemExit => error
    raise unless error.success?
    abort "Test exited before the runner finished"
  end
end

exit Runner.run(ARGV.shift) if $PROGRAM_NAME == __FILE__
