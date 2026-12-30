require "json"

class JsonTest < Minitest::Test
  def test_generate_and_parse
    data = { "items" => ["日本語", 42, true, nil] }
    json = '{"items":["日本語",42,true,null]}'
    assert_equal json, JSON.generate(data)
    assert_equal data, JSON.parse(json)
  end
end
