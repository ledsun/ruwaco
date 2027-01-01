require "active_support"

class ActiveSupportTest < Minitest::Test
  def test_json
    assert_equal '{"name":"Ruby"}', ActiveSupport::JSON.encode(name: "Ruby")
  end
end
