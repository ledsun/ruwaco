require "stringio"

class StringIOTest < Minitest::Test
  def test_write_and_rewind
    io = StringIO.new
    io.write("日本語\nRuby")
    io.rewind
    assert_equal "日本語\n", io.gets
    assert_equal "Ruby", io.read
  end
end
