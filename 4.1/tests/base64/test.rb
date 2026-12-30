require "base64"

class Base64Test < Minitest::Test
  def test_strict_encode_and_decode
    bytes = "\x00\xFF\xFE\x01".b
    encoded = "AP/+AQ=="
    assert_equal encoded, Base64.strict_encode64(bytes)
    assert_equal bytes, Base64.strict_decode64(encoded)
  end
end
