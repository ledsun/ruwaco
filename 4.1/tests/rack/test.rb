require "rack"

class RackTest < Minitest::Test
  def test_parse_query
    assert_equal({ "q" => "hello world" }, Rack::Utils.parse_query("q=hello+world"))
  end
end
