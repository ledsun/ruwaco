require_relative "../scripts/run_tests"

def expect_boot_error
  yield
  raise "Expected runner startup failure to stop verification"
rescue GuestBootError
end

expect_boot_error do
  command("wasm", RbConfig.ruby, "-e", 'warn "RUWACO_BOOT_ERROR=1"; exit 1')
end
begin
  command("wasm", RbConfig.ruby, "-e", "exit 1")
  raise "Expected unmarked exit to stop verification"
rescue SystemExit => error
  raise unless !error.success? && error.message.start_with?("wasm failed")
end

Dir.mktmpdir do |gems|
  expect_boot_error { wasm_result(gems) { raise GuestBootError } }
  File.write("#{gems}/stringio.so", "host extension")
  expect_boot_error do
    wasm_result(gems, builtin: true) { |path| raise GuestBootError if path.nil?; true }
  end
  expect_boot_error { wasm_result(gems) { raise GuestBootError } }
  { true => "pack-exclude", nil => "fail" }.each do |retry_result, expected|
    attempts = 0
    result = wasm_result(gems) do |path, exclude|
      attempts += 1
      raise unless path == gems
      raise GuestBootError unless exclude
      retry_result
    end
    raise unless attempts == 2 && result == expected
  end
end

wasmtime = ENVIRONMENTS.fetch("wasmtime-b")
legacy = wasmtime.except("source", "artifact", "binary", "stdlib").merge(
  "target" => "wasm32-unknown-wasip1", "profile" => "full"
)
old = { "wasmtime-b" => legacy, "chromium-a" => legacy.merge("runtime" => "chromium") }
raise unless compatible_environments?(old, ENVIRONMENTS)
raise if compatible_environments?(old, ENVIRONMENTS.except("wasmtime-b"))
raise if compatible_environments?(ENVIRONMENTS, ENVIRONMENTS.except("chromium-b"))
raise if compatible_environments?(old, ENVIRONMENTS.merge("wasmtime-b" => wasmtime.merge("binary" => "other")))

Bundler.with_unbundled_env do
  Dir.mktmpdir do |dir|
    # A local dependency keeps the first resolution independent of RubyGems.org.
    File.write("#{dir}/demo.gemspec", <<~GEMSPEC)
      Gem::Specification.new do |spec|
        spec.name = "demo"
        spec.version = "1.0"
        spec.authors = ["Test"]
        spec.summary = "Fixture"
      end
    GEMSPEC
    File.write("#{dir}/helper.gemspec", File.read("#{dir}/demo.gemspec").sub("demo", "helper"))
    gemfile = "#{dir}/Gemfile"
    lock = "#{dir}/Gemfile.lock"
    gems = "#{dir}/bundle"
    File.write(gemfile, <<~GEMFILE)
      gem "demo", path: "."
      gem "helper", path: ".", group: :support
    GEMFILE
    bundle = install_bundle(dir, gems)
    version, _, paths, original_specs, direct = bundle_specs(bundle, "demo")
    raise unless direct == %w[demo helper]
    raise "Expected target and support gem" unless version == "1.0" && paths.size == 2
    File.write("#{dir}/data.gemspec", File.read("#{dir}/demo.gemspec").sub("demo", "data"))
    FileUtils.mkdir_p("#{dir}/lookup/include")
    File.write("#{dir}/lookup/include/Gemfile", <<~GEMFILE)
      eval_gemfile "../../Gemfile"
      gem "data", path: "../.."
    GEMFILE
    expanded = install_bundle(dir, "#{dir}/expanded", test_path("lookup/test.rb", "include/Gemfile"))
    _, _, _, versions, expanded_direct = bundle_specs(expanded, "demo", expanded: true)
    additions = expanded_direct - direct
    check_additions(original_specs, versions, additions)
    raise unless additions == ["data"]
    [versions.merge("helper" => "2"), versions.except("demo"), original_specs].each do |invalid|
      begin
        check_additions(original_specs, invalid, additions)
        raise "Accepted invalid include bundle"
      rescue SystemExit => error
        raise if error.success?
      end
    end
    original = File.binread(lock)
    bundle.call("check frozen mode", "exec", "ruby", "-e", "abort unless Bundler.frozen_bundle?")
    install_bundle(dir, gems)
    raise "Lockfile changed" unless File.binread(lock) == original

    File.write(gemfile, 'gem "demo", "= 1.0", path: "."')
    begin
      install_bundle(dir, gems)
      raise "Expected a stale lockfile to stop the run"
    rescue SystemExit => error
      raise unless !error.success? && error.message.start_with?("dependencies failed")
    end
    raise "Stale lockfile overwritten" unless File.binread(lock) == original
  end
end

Dir.mktmpdir do |dir|
  files = %w[Gemfile Gemfile.lock test.rb build.sh]
  files.each { |name| File.write("#{dir}/#{name}", "original") }
  file = "#{dir}/results.toml"
  verified = { "gem" => "demo", "version" => "1", "build" => "build.sh",
               "environment" => "wasi", "result" => "need-build", "sha256" => fingerprint(dir) }
  check = lambda do |expected, result: "fail", version: "1", environment: "wasi"|
    File.write(file, TomlRB.dump("results" => [verified]))
    record(dir, "demo", version, environment, result)
    rows = TomlRB.load_file(file).fetch("results")
    row = rows.find { |r| r["version"] == version && r["environment"] == environment }
    raise rows.inspect unless row.fetch("result") == expected
    if version != "1" || environment != "wasi"
      raise unless rows.include?(verified)
    end
  end
  check.call("need-build")
  check.call("pass", result: "pass")
  check.call("fail", version: "2")
  check.call("fail", environment: "other")
  files.each do |name|
    File.write("#{dir}/#{name}", "changed")
    check.call("fail")
    File.write("#{dir}/#{name}", "original")
  end
  File.delete("#{dir}/build.sh")
  check.call("fail")
end
Dir.mktmpdir do |dir|
  %w[first second].each { |feature| Dir.mkdir("#{dir}/#{feature}") }
  %w[Gemfile Gemfile.lock first/test.rb second/test.rb first/build.sh].each { |name| File.write("#{dir}/#{name}", name) }
  raise unless test_files(dir) == %w[first/test.rb second/test.rb]
  record(dir, "demo", "1", "wasi", "need-build", "first/test.rb")
  File.write("#{dir}/second/test.rb", "changed")
  record(dir, "demo", "1", "wasi", "fail", "second/test.rb")
  record(dir, "demo", "1", "wasi", "fail", "first/test.rb")
  first = TomlRB.load_file("#{dir}/first/results.toml").fetch("results").fetch(0)
  raise unless first["result"] == "need-build" && first["build"] == "first/build.sh"
  raise if first.key?("test") || File.exist?("#{dir}/results.toml")
  raise unless first.fetch("sha256").keys.sort == %w[Gemfile Gemfile.lock first/build.sh first/test.rb]
  file = "#{dir}/second/results.toml"
  second = TomlRB.load_file(file).fetch("results").fetch(0)
  raise unless second["result"] == "fail" && !second.key?("build")
  raise unless second["sha256"].keys.sort == %w[Gemfile Gemfile.lock second/test.rb]
  second["reason"] = "Missing socket"
  annotated = TomlRB.dump("results" => [second])
  File.write(file, annotated)
  record(dir, "demo", "1", "wasi", "fail", "second/test.rb")
  raise unless File.read(file) == annotated
  record(dir, "demo", "1", "wasi", "pass", "second/test.rb")
  raise if TomlRB.load_file(file)["results"].first.key?("reason")
  File.write(file, annotated)
  File.write("#{dir}/second/test.rb", "new inputs")
  record(dir, "demo", "1", "wasi", "fail", "second/test.rb")
  raise if TomlRB.load_file(file)["results"].first.key?("reason")
end
Dir.mktmpdir do |dir|
  FileUtils.mkdir_p("#{dir}/first/include")
  %w[Gemfile Gemfile.lock test.rb first/test.rb first/include/Gemfile first/include/Gemfile.lock].each do |file|
    File.write("#{dir}/#{file}", file)
  end
  raise unless test_path("test.rb", "include/Gemfile") == "include/Gemfile"
  raise unless test_files(dir) == %w[test.rb first/test.rb]
  baseline = fingerprint(dir)
  record(dir, "demo", "1", "wasi", "pack-include", "first/test.rb", additions: ["data"])
  record(dir, "demo", "1", "wasi", "pack-exclude")
  first = TomlRB.load_file("#{dir}/first/results.toml").fetch("results").fetch(0)
  default = TomlRB.load_file("#{dir}/results.toml").fetch("results").fetch(0)
  raise unless first["include"] == ["data"] && !first.key?("exclude")
  raise unless default["exclude"] == ["**/*.so"] && !default.key?("include")
  raise unless first["sha256"].key?("first/include/Gemfile")
  File.write("#{dir}/first/include/Gemfile.lock", "changed")
  raise if first["sha256"] == fingerprint(dir, "first/test.rb")
  raise unless baseline == fingerprint(dir)
end
Dir.mktmpdir do |dir|
  FileUtils.mkdir_p("#{dir}/highlight")
  %w[Gemfile Gemfile.lock test.rb highlight/test.rb].each { |file| File.write("#{dir}/#{file}", file) }
  test = "highlight/test.rb"
  baseline = fingerprint(dir)
  raise unless test_gemfile(dir, test) == "Gemfile"
  %w[highlight/Gemfile highlight/Gemfile.lock].each { |file| File.write("#{dir}/#{file}", file) }
  raise unless test_gemfile(dir, test) == "highlight/Gemfile"
  local = fingerprint(dir, test)
  raise unless local.keys.sort == %w[highlight/Gemfile highlight/Gemfile.lock highlight/test.rb]
  File.write("#{dir}/highlight/Gemfile.lock", "changed")
  updated = fingerprint(dir, test)
  raise if updated == local
  raise unless fingerprint(dir) == baseline
  File.write("#{dir}/Gemfile.lock", "changed")
  raise unless fingerprint(dir, test) == updated
end
puts "Runner tests passed"
