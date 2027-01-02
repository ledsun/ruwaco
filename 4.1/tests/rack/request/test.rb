require "rack"
require "stringio"

class RackRequestTest < Minitest::Test
  def test_query_and_form
    request = Rack::Request.new(
      "REQUEST_METHOD" => "POST", "QUERY_STRING" => "page=2",
      "CONTENT_TYPE" => "application/x-www-form-urlencoded",
      "rack.input" => StringIO.new("name=Ruby+Wasm")
    )
    assert_equal({ "page" => "2", "name" => "Ruby Wasm" }, request.params)
  end
end
