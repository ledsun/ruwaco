require_relative "run_tests"

name, wasm, test = ARGV
abort "Usage: #{$PROGRAM_NAME} GEM path/to/ruby.wasm [feature/test.rb]" unless
  (2..3).cover?(ARGV.size) && name.match?(/\A[\w-][\w.-]*\z/)

dir = "#{ROOT}/#{MINOR}/tests/#{name}"
abort "Missing build.sh for #{name}" unless File.file?("#{dir}/build.sh")

tests = test_files(dir)
if test
  abort "Unknown test: #{test}" unless tests.include?(test)
  tests = [test]
end

config = ENVIRONMENTS.fetch("chromium-b")
check_versions(config)
mounts = [["/test", dir], ["/minitest", "#{MINITEST.full_gem_path}/lib"],
          ["/scripts", "#{ROOT}/scripts"]]
failed = tests.reject do |file|
  puts "== static chromium #{name}/#{file}"
  command("wasm", "node", "scripts/chromium.mjs", config.fetch("version"), wasm,
          JSON.generate(mounts), "--disable-gems", "-I/minitest", "-r/bundle/setup.rb",
          "/scripts/guest.rb", config.fetch("ruby"), file,
          seconds: config.fetch("timeout_seconds"))
end
abort "Failed: #{failed.join(', ')}" unless failed.empty?
