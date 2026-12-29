require_relative "../scripts/run_tests"

Bundler.with_unbundled_env do
  ACTIVE_ENVIRONMENTS.each_value do |config|
    Dir.mktmpdir do |temp|
      prepare(config, temp)
      Dir.mkdir("#{temp}/test")
      command = guest_command(config, temp, "#{temp}/test", "#{MINITEST.full_gem_path}/lib", temp, [])

      {
        "assert true" => [0, "1 runs, 1 assertions"],
        "flunk" => [1, "RUWACO_EXIT=1"],
        "raise 'unexpected'" => [1, "RUWACO_EXIT=1"],
        "skip" => [1, "Skipped tests"],
        nil => [1, "No tests ran"]
      }.each do |body, (code, message)|
        File.write("#{temp}/test/test.rb", <<~TEST)
          class ExampleTest < Minitest::Test
            #{ "def test_example = (#{body})" if body }
          end
        TEST
        output, status = Open3.capture2e("timeout", "180", *command)
        raise "#{body.inspect}: #{output}" unless status.exitstatus == code && output.include?(message)
        marked = output.lines.last&.strip == "RUWACO_EXIT=1"
        raise output unless marked == (message == "RUWACO_EXIT=1")
      end
    end
  end
end
puts "Runner tests passed"
