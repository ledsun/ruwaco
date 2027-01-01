require "securerandom"

class SecureRandomTest < Minitest::Test
  def test_uuid
    assert_match(/\A[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/, SecureRandom.uuid)
  end
end
