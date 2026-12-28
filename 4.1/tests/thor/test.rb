require "thor"

class ThorTest < Minitest::Test
  def test_snake_case
    assert_equal "hello_world", Thor::Util.snake_case("HelloWorld")
  end
end
