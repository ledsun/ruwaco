require "strscan"

class StringScannerTest < Minitest::Test
  def test_scan_advances_to_next_token
    scanner = StringScanner.new("item42")
    assert_equal "item", scanner.scan(/[a-z]+/)
    assert_equal "42", scanner.scan(/\d+/)
    assert scanner.eos?
  end
end
