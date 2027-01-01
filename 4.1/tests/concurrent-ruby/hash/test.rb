require "concurrent/hash"

class ConcurrentHashTest < Minitest::Test
  def test_nested_defaults
    translations = Concurrent::Hash.new { |hash, locale| hash[locale] = Concurrent::Hash.new }
    translations[:en][:hello] = "Hello"
    assert_equal "Hello", translations[:en][:hello]
    assert_empty translations[:ja]
  end
end
