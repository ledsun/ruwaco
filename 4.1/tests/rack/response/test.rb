require "rack"

class RackResponseTest < Minitest::Test
  def test_finish
    response = Rack::Response.new([], 201, "content-type" => "text/plain")
    response.write("Hello")
    status, headers, body = response.finish
    assert_equal 201, status
    assert_equal "text/plain", headers["content-type"]
    assert_equal ["Hello"], body.to_enum(:each).to_a
  end
end
