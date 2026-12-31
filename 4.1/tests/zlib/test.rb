require "zlib"

class ZlibTest < Minitest::Test
  def test_deflate_and_inflate
    data = "Ruby on Wasm\n" * 100
    compressed = Zlib::Deflate.deflate(data)
    assert_operator compressed.bytesize, :<, data.bytesize
    assert_equal data, Zlib::Inflate.inflate(compressed)
  end
end
