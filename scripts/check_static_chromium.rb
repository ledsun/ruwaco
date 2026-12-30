require_relative "run_tests"

name, wasm = ARGV
abort "Usage: #{$PROGRAM_NAME} GEM path/to/ruby.wasm" unless
  ARGV.size == 2 && name.match?(/\A[\w-][\w.-]*\z/)

dir = "#{ROOT}/#{MINOR}/tests/#{name}"
abort "Missing build.sh for #{name}" unless File.file?("#{dir}/build.sh")

config = ENVIRONMENTS.fetch("chromium-b")
check_versions(config)
mounts = [["/test", dir], ["/minitest", "#{MINITEST.full_gem_path}/lib"],
          ["/scripts", "#{ROOT}/scripts"]]
command("static chromium", "node", "scripts/chromium.mjs", config.fetch("version"), wasm,
        JSON.generate(mounts), "--disable-gems", "-I/minitest", "-r/bundle/setup.rb",
        "/scripts/guest.rb", config.fetch("ruby"),
        seconds: config.fetch("timeout_seconds"))
