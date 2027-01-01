require "active_support"

class ActiveSupportTest < Minitest::Test
  def test_active_support
    assert_equal 8, ActiveSupport::VERSION::MAJOR
  end
end
