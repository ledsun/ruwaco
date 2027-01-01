require "active_support/core_ext/object/blank"

class ActiveSupportTest < Minitest::Test
  def test_presence
    assert_nil "　".presence
    assert_equal 0, 0.presence
  end
end
