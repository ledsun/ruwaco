require "csv"

class CsvEncodingTest < Minitest::Test
  def test_shift_jis
    data = "1,\x93\xFA\x96\x7B\n".b.force_encoding("Shift_JIS")
    row = CSV.parse_line(data)
    assert_equal Encoding::Shift_JIS, row.last.encoding
    assert_equal "日本", row.last.encode("UTF-8")
  end
end
