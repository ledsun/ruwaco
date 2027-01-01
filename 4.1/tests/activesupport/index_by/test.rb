require "active_support/core_ext/enumerable"

class ActiveSupportTest < Minitest::Test
  def test_index_by
    posts = [{ id: 2, title: "News" }, { id: 1, title: "About" }]
    assert_equal({ 2 => posts.first, 1 => posts.last }, posts.index_by { |post| post[:id] })
  end
end
