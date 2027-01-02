require "active_support"
require "active_support/message_encryptor"

class ActiveSupportMessageEncryptorTest < Minitest::Test
  def test_round_trip
    encryptor = ActiveSupport::MessageEncryptor.new("x" * 32, cipher: "aes-256-gcm")
    encrypted = encryptor.encrypt_and_sign("hello")
    assert_equal "hello", encryptor.decrypt_and_verify(encrypted)
  end
end
