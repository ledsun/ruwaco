require "liquid"

class LiquidTest < Minitest::Test
  def test_render
    template = Liquid::Template.parse("Hello, {{ name | upcase }}!")
    assert_equal "Hello, WASM!", template.render("name" => "wasm")
  end
end
