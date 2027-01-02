require "rack"

class RackMockRequestTest < Minitest::Test
  def test_get
    app = ->(env) { [200, { "content-type" => "text/plain" }, [env.fetch("PATH_INFO")]] }
    response = Rack::MockRequest.new(app).get("/hello")
    assert_equal 200, response.status
    assert_equal "/hello", response.body
  end
end
