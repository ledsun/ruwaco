require "active_support/inflector"

class ActiveSupportTest < Minitest::Test
  def test_inflector
    assert_equal "BlogPost", ActiveSupport::Inflector.camelize("blog_post")
    assert_equal "people", ActiveSupport::Inflector.pluralize("person")
  end
end
