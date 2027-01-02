require "stringio"
require "zlib"

class ZlibGzipTest < Minitest::Test
  def test_round_trip
    buffer = StringIO.new("".b)
    writer = Zlib::GzipWriter.new(buffer)
    writer.write("Ruby on Wasm")
    writer.finish
    buffer.rewind
    Zlib::GzipReader.wrap(buffer) do |reader|
      assert_equal "Ruby on Wasm", reader.read
    end
  end
end
