require "csv"
require "digest"
require "toml-rb"

module Results
  HEADER = %w[gem version test environment result].freeze

  def self.build_passes(dir)
    file = File.join(dir, "build-results.toml")
    script = File.join(dir, "build.sh")
    return [] unless File.file?(file) && File.file?(script)

    digest = Digest::SHA256.file(script).hexdigest
    TomlRB.load_file(file).fetch("results").select do |build|
      build.fetch("result") == "pass" && build.dig("sha256", "build.sh") == digest
    end
  end

  def self.same_experiment?(entry, build)
    inputs = entry["sha256"]
    inputs && %w[Gemfile Gemfile.lock test.rb].all? { |key| inputs.key?(key) } &&
      inputs == build.fetch("sha256").except("build.sh") &&
      %w[gem version test environment].all? { |key| entry.fetch(key) == build.fetch(key) }
  end

  def self.generate(root)
    rows = Dir["#{root}/tests/*/results.toml"].flat_map do |file|
      builds = build_passes(File.dirname(file))
      TomlRB.load_file(file).fetch("results").map do |entry|
        if entry.fetch("result") == "fail" && builds.any? { |build| same_experiment?(entry, build) }
          entry = entry.merge("result" => "need-build")
        end
        HEADER.map { |key| entry.fetch(key) }
      end
    end
    CSV.generate(encoding: "UTF-8", row_sep: "\n") do |csv|
      csv << HEADER
      rows.sort.each { |row| csv << row }
    end
  end
end

if $PROGRAM_NAME == __FILE__
  root = ARGV.fetch(0, "4.1")
  File.binwrite("#{root}/gems.csv", Results.generate(root))
end
