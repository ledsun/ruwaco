require "active_support"

class ActiveSupportTest < Minitest::Test
  def test_number_helper
    assert_equal "$1,234.50", ActiveSupport::NumberHelper.number_to_currency(1234.5)
  end
end
