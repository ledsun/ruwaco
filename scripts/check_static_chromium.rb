require_relative "run_tests"

name, wasm, test = ARGV
abort "Usage: #{$PROGRAM_NAME} GEM path/to/ruby.wasm [feature/test.rb]" unless
  (2..3).cover?(ARGV.size) && name.match?(/\A[\w-][\w.-]*\z/)

dir = "#{ROOT}/#{MINOR}/tests/#{name}"
test ||= "test.rb"
abort "Unknown test: #{test}" unless test_files(dir).include?(test)
dir = File.join(dir, File.dirname(test))
abort "Missing build.sh for #{name}/#{test}" unless File.file?("#{dir}/build.sh")

config = ENVIRONMENTS.fetch("chromium-b")
check_versions(config)
mounts = [["/test", dir], ["/minitest", "#{MINITEST.full_gem_path}/lib"],
          ["/scripts", "#{ROOT}/scripts"]]
command("static chromium #{name}/#{test}", "node", "scripts/chromium.mjs", config.fetch("version"), wasm,
        JSON.generate(mounts), "--disable-gems", "-I/minitest", "-r/bundle/setup.rb",
        "/scripts/guest.rb", config.fetch("ruby"), seconds: config.fetch("timeout_seconds"))
