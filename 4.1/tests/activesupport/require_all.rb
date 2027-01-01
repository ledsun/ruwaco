require "active_support/all"

class ActiveSupportTest < Minitest::Test
  def test_all
    assert_equal "BlogPost", "blog_post".camelize
  end
end
