require "active_support"
require "active_support/message_verifier"

class ActiveSupportMessageVerifierTest < Minitest::Test
  def test_verify
    verifier = ActiveSupport::MessageVerifier.new("test secret", digest: "SHA256")
    signed = verifier.generate("hello")
    assert_equal "hello", verifier.verify(signed)
    assert_nil verifier.verified(signed + "x")
  end
end
