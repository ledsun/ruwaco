require_relative "../scripts/run_tests"

Dir.mktmpdir do |dir|
  files = %w[Gemfile Gemfile.lock test.rb build.sh]
  files.each { |name| File.write("#{dir}/#{name}", "original") }
  file = "#{dir}/results.toml"
  verified = { "gem" => "demo", "version" => "1", "test" => "test.rb",
               "environment" => "wasi", "result" => "need-build", "sha256" => fingerprint(dir) }
  check = lambda do |expected, passed: false, version: "1", environment: "wasi"|
    File.write(file, TomlRB.dump("results" => [verified]))
    record(dir, "demo", version, environment, passed)
    rows = TomlRB.load_file(file).fetch("results")
    row = rows.find { |r| r["version"] == version && r["environment"] == environment }
    raise rows.inspect unless row.fetch("result") == expected
    if version != "1" || environment != "wasi"
      raise unless rows.include?(verified)
    end
  end
  check.call("need-build")
  check.call("pass", passed: true)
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
puts "Runner tests passed"
