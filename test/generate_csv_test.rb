require "tmpdir"
require "fileutils"
require_relative "../scripts/generate_csv"

Dir.mktmpdir do |root|
  header = "gem,version,test,environment,result\n"
  raise unless Results.generate(root) == header

  dir = "#{root}/tests/demo"
  FileUtils.mkdir_p(dir)
  rows = %w[b a].map do |id|
    Results::HEADER.zip(["demo", "1", '例, "x".rb', id, "fail"]).to_h
  end
  File.write("#{dir}/results.toml", TomlRB.dump("results" => rows))
  expected = header + %w[a b].map { |id| %(demo,1,"例, ""x"".rb",#{id},fail) + "\n" }.join
  2.times { raise unless Results.generate(root) == expected }
end
Dir.mktmpdir do |root|
  dir = "#{root}/tests/demo"
  FileUtils.mkdir_p(dir)
  File.write("#{dir}/build.sh", "exit 1")
  hashes = { "Gemfile" => "a", "Gemfile.lock" => "b", "test.rb" => "c" }
  standard = Results::HEADER.zip(%w[demo 1 test.rb wasi fail]).to_h.merge("sha256" => hashes)
  build = standard.merge("result" => "pass",
                         "sha256" => hashes.merge("build.sh" => Digest::SHA256.hexdigest("exit 1")))
  check = lambda do |entry, custom, expected|
    File.write("#{dir}/results.toml", TomlRB.dump("results" => [entry]))
    File.write("#{dir}/build-results.toml", TomlRB.dump("results" => [custom]))
    raise unless CSV.parse(Results.generate(root)).last.last == expected
  end
  check.call(standard, build, "need-build")
  check.call(standard.merge("result" => "pass"), build, "pass")
  check.call(standard, build.merge("result" => "fail"), "fail")
  %w[gem version test environment].each do |key|
    check.call(standard, build.merge(key => "other"), "fail")
  end
  hashes.each_key do |key|
    check.call(standard.merge("sha256" => hashes.merge(key => "other")), build, "fail")
  end
  File.write("#{dir}/build.sh", "changed")
  check.call(standard, build, "fail")
end
puts "CSV tests passed"
