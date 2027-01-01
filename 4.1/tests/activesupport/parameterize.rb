require "active_support/inflector"

class ActiveSupportTest < Minitest::Test
  def test_parameterize
    assert_equal "cafe-au-lait", ActiveSupport::Inflector.parameterize("Café au lait!")
  end
end
