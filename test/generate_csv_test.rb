require "tmpdir"
require "fileutils"
require_relative "../scripts/generate_csv"

Dir.mktmpdir do |root|
  header = "gem,version,environment,result\n"
  raise unless Results.generate(root) == header

  dir = "#{root}/tests/demo"
  FileUtils.mkdir_p(dir)
  rows = %w[b a].map do |id|
    { "gem" => "demo", "version" => "1", "test" => "test.rb",
      "environment" => %(例, "#{id}"), "result" => "fail" }
  end
  File.write("#{dir}/results.toml", TomlRB.dump("results" => rows))
  expected = header + %w[a b].map { |id| %(demo,1,"例, ""#{id}""",fail) + "\n" }.join
  2.times { raise unless Results.generate(root) == expected }
end
puts "CSV tests passed"
