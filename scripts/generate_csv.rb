require "csv"
require "toml-rb"

module Results
  HEADER = %w[gem version environment feature result].freeze

  def self.generate(root)
    rows = Dir["#{root}/tests/*/results.toml"].flat_map do |file|
      TomlRB.load_file(file).fetch("results").map do |entry|
        test = entry.fetch("test")
        feature = test == "test.rb" ? "" : test.delete_suffix(".rb")
        HEADER.map { |key| key == "feature" ? feature : entry.fetch(key) }
      end
    end
    CSV.generate(encoding: "UTF-8", row_sep: "\n", quote_empty: false) do |csv|
      csv << HEADER
      rows.sort.each { |row| csv << row }
    end
  end
end

if $PROGRAM_NAME == __FILE__
  root = ARGV.fetch(0, "4.1")
  File.binwrite("#{root}/gems.csv", Results.generate(root))
end
