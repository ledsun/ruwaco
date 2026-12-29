require "bigdecimal"

class BigDecimalTest < Minitest::Test
  def test_decimal_addition
    sum = BigDecimal("0.1") + BigDecimal("0.2")
    assert_equal "0.3", sum.to_s("F")
  end
end
