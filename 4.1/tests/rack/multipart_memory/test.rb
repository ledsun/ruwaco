require "rack"
require "stringio"

class RackMultipartMemoryTest < Minitest::Test
  def test_file_upload
    body = [
      "--boundary",
      'Content-Disposition: form-data; name="file"; filename="hello.txt"',
      "Content-Type: text/plain", "", "Hello", "--boundary--", ""
    ].join("\r\n")
    env = {
      "rack.multipart.tempfile_factory" => ->(_filename, _type) { StringIO.new },
      "CONTENT_TYPE" => "multipart/form-data; boundary=boundary",
      "CONTENT_LENGTH" => body.bytesize.to_s,
      "rack.input" => StringIO.new(body)
    }
    file = Rack::Multipart.parse_multipart(env).fetch("file")
    assert_equal "hello.txt", file[:filename]
    assert_equal "Hello", file[:tempfile].read
  ensure
    env["rack.tempfiles"]&.each(&:close)
  end
end
