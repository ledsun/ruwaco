require "active_support"
require "active_support/core_ext/integer/time"

class ActiveSupportTest < Minitest::Test
  def test_duration
    assert_equal 93_600, (1.day + 2.hours).to_i
  end
end
