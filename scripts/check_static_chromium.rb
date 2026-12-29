require_relative "run_tests"

name, wasm = ARGV
abort "Usage: #{$PROGRAM_NAME} sqlite3|nokogiri|prism|parser|racc path/to/ruby.wasm" unless
  %w[sqlite3 nokogiri prism parser racc].include?(name) && ARGV.size == 2

config = ENVIRONMENTS.fetch("chromium-a")
check_versions(config)
mounts = [["/test", "#{ROOT}/#{MINOR}/tests/#{name}"], ["/minitest", "#{MINITEST.full_gem_path}/lib"],
          ["/scripts", "#{ROOT}/scripts"]]
args = ["--disable-gems", "-I/minitest"]
args << "-rrubygems" if name == "nokogiri"
command("static chromium", "node", "scripts/chromium.mjs", config.fetch("version"), wasm,
        JSON.generate(mounts), *args, "-r/bundle/setup.rb", "/scripts/guest.rb", config.fetch("ruby"),
        seconds: config.fetch("timeout_seconds"))
