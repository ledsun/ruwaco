require_relative "../scripts/run_tests"

Dir.mktmpdir do |gems|
  raise unless wasm_result(gems, builtin: true) { |path| raise if path; true } == "builtin"
  attempts = []
  raise unless wasm_result(gems, builtin: true) { |path| attempts << path; path == gems } == "pass"
  raise unless attempts == [nil, gems]
  attempts = []
  raise unless wasm_result(gems) { |path| attempts << path; nil } == "fail"
  raise unless attempts == [gems]

  Dir.mkdir("#{gems}/lib")
  File.write("#{gems}/lib/parser.rb", "ruby")
  File.write("#{gems}/lib/parser.so", "native")
  raise unless wasm_result(gems) { |path| path == gems } == "pass"

  result = wasm_result(gems) do |path, exclude|
    raise unless File.read("#{path}/lib/parser.rb") == "ruby"
    exclude
  end
  raise unless result == "pack-exclude"
  raise unless File.read("#{gems}/lib/parser.so") == "native"
  raise unless wasm_result(gems) { false } == "fail"

  File.write("#{gems}/Gemfile", "")
  File.write("#{gems}/Gemfile.lock", "")
  File.write("#{gems}/test.rb", "")
  File.write("#{gems}/build.sh", "")
  %w[need-build fail builtin pack-exclude].each do |outcome|
    record(gems, "example", "1", "test", outcome)
    row = TomlRB.load_file("#{gems}/results.toml").fetch("results").fetch(0)
    raise unless row.fetch("result") == (outcome == "fail" ? "need-build" : outcome)
  end
end

Bundler.with_unbundled_env do
  ENVIRONMENTS.each_value do |config|
    Dir.mktmpdir do |temp|
      prepare(config, temp)
      defaults = default_specs(config, temp)
      raise unless builtin_candidate?(defaults, "strscan", "3.2.1")
      raise if builtin_candidate?(defaults, "strscan", "3.2")
      raise if builtin_candidate?(["minitest-6.1.0.gemspec"], "minitest", "6.1.0")
      FileUtils.mkdir_p("#{temp}/test/named")
      gems = "#{temp}/gems"
      FileUtils.mkdir_p("#{gems}/lib")
      File.write("#{gems}/lib/fixture.rb", "FIXTURE = 42")
      mount = config.fetch("source") == "npm" ? "/gems" : "/bundle"
      bare = guest_command(config, temp, "#{temp}/test", "#{MINITEST.full_gem_path}/lib",
                           nil, ["-I#{mount}/lib"])
      raise if bare.any? { |arg| arg.include?("#{mount}/lib") || arg.end_with?("::/bundle") }
      command = guest_command(config, temp, "#{temp}/test", "#{MINITEST.full_gem_path}/lib",
                              gems, ["-I#{mount}/lib"], "named/test.rb")

      {
        "assert_equal 42, FIXTURE" => [0, "1 runs, 1 assertions"],
        "flunk" => [1, "RUWACO_EXIT=1"],
        "raise 'unexpected'" => [1, "RUWACO_EXIT=1"],
        "skip" => [1, "Skipped tests"],
        nil => [1, "No tests ran"]
      }.each do |body, (code, message)|
        File.write("#{temp}/test/named/test.rb", <<~TEST)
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

      # Minitest requires stringio before the test file is loaded.
      File.write("#{gems}/lib/stringio.so", "host extension")
      output, status = Open3.capture2e("timeout", "180", *command)
      raise output unless status.exitstatus == 1 && output.include?("NotImplementedError") &&
                          output.lines.last&.strip == "RUWACO_BOOT_ERROR=1"

      packed = pack_bundle(config, temp, gems, "fixture")
      raise unless File.exist?("#{gems}/lib/stringio.so")
      FileUtils.remove_entry(gems)
      File.write("#{temp}/test/named/test.rb", <<~TEST)
        require "fixture"
        class PackedTest < Minitest::Test
          def test_packed
            assert_equal 42, FIXTURE
            refute File.exist?("#{mount}/lib/stringio.so")
          end
        end
      TEST
      retry_cmd = guest_command(config, temp, "#{temp}/test", "#{MINITEST.full_gem_path}/lib",
                                gems, ["-I#{mount}/lib"], "named/test.rb", packed: packed)
      output, status = Open3.capture2e("timeout", "180", *retry_cmd)
      raise output unless status.success? && output.include?("1 runs, 2 assertions")
    end
  end
end
puts "Runner tests passed"
