require "active_support/core_ext/hash/indifferent_access"

class ActiveSupportTest < Minitest::Test
  def test_nested_indifferent_access
    params = { "user" => { name: "太郎" } }.with_indifferent_access
    assert_equal "太郎", params[:user]["name"]
    params["user"][:name] = "花子"
    assert_equal "花子", params[:user]["name"]
  end
end
