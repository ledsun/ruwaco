require "csv"

class CsvTest < Minitest::Test
  def test_generate_and_parse
    rows = [["言語", "説明"], ["Ruby", "a,b"]]
    csv = "言語,説明\nRuby,\"a,b\"\n"
    assert_equal csv, CSV.generate { |out| rows.each { |row| out << row } }
    assert_equal rows, CSV.parse(csv)
  end
end
