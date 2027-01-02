require "tmpdir"
require "fileutils"
require_relative "../scripts/generate_csv"

Dir.mktmpdir do |root|
  header = "environment,gem,version,feature,result\n"
  raise unless Results.generate(root) == header

  dir = "#{root}/tests/demo"
  FileUtils.mkdir_p(dir)
  rows = %w[b a].map do |id|
    { "gem" => "demo", "version" => "1",
      "environment" => %(例, "#{id}"), "result" => "fail" }
  end
  FileUtils.mkdir_p("#{dir}/require_all")
  File.write("#{dir}/require_all/results.toml", TomlRB.dump("results" => [rows.last.merge("result" => "pass")]))
  File.write("#{dir}/results.toml", TomlRB.dump("results" => rows))
  expected = header + <<~CSV
    "例, ""a""",demo,1,,fail
    "例, ""a""",demo,1,require_all,pass
    "例, ""b""",demo,1,,fail
  CSV
  2.times { raise unless Results.generate(root) == expected }
end
puts "CSV tests passed"
