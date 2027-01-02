require "liquid"

class LiquidMathFiltersTest < Minitest::Test
  def test_decimal_arithmetic
    template = Liquid::Template.parse("{{ price | times: 3 | plus: 0.2 }}")
    assert_equal "0.5", template.render!("price" => "0.1")
  end
end
