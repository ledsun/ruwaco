require_relative "../scripts/run_tests"

Dir.mktmpdir do |gems|
  attempts = []
  raise unless wasm_result(gems) { |path| attempts << path; nil } == "fail"
  raise unless attempts == [gems]

  Dir.mkdir("#{gems}/lib")
  File.write("#{gems}/lib/parser.rb", "ruby")
  File.write("#{gems}/lib/parser.so", "native")
  raise unless wasm_result(gems) { |path| path == gems } == "pass"

  result = wasm_result(gems) do |path|
    raise unless File.read("#{path}/lib/parser.rb") == "ruby"
    !File.exist?("#{path}/lib/parser.so")
  end
  raise unless result == "pack-exclude"
  raise unless File.read("#{gems}/lib/parser.so") == "native"
  raise unless wasm_result(gems) { false } == "fail"

  File.write("#{gems}/Gemfile", "")
  File.write("#{gems}/Gemfile.lock", "")
  File.write("#{gems}/test.rb", "")
  File.write("#{gems}/build.sh", "")
  %w[need-build fail pack-exclude].each do |outcome|
    record(gems, "example", "1", "test", outcome)
    row = TomlRB.load_file("#{gems}/results.toml").fetch("results").fetch(0)
    raise unless row.fetch("result") == (outcome == "fail" ? "need-build" : outcome)
  end
end

Bundler.with_unbundled_env do
  ENVIRONMENTS.each_value do |config|
    Dir.mktmpdir do |temp|
      prepare(config, temp)
      Dir.mkdir("#{temp}/test")
      Dir.mkdir("#{temp}/lib")
      File.write("#{temp}/lib/fixture.rb", "FIXTURE = 42")
      mount = config.fetch("source") == "npm" ? "/gems" : "/bundle"
      command = guest_command(config, temp, "#{temp}/test", "#{MINITEST.full_gem_path}/lib",
                              temp, ["-I#{mount}/lib"])

      {
        "assert_equal 42, FIXTURE" => [0, "1 runs, 1 assertions"],
        "flunk" => [1, "RUWACO_EXIT=1"],
        "raise 'unexpected'" => [1, "RUWACO_EXIT=1"],
        "skip" => [1, "Skipped tests"],
        nil => [1, "No tests ran"]
      }.each do |body, (code, message)|
        File.write("#{temp}/test/test.rb", <<~TEST)
          require "fixture"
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
