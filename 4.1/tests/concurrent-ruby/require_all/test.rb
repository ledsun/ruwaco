require "concurrent"

class ConcurrentRequireAllTest < Minitest::Test
  def test_map
    cache = Concurrent::Map.new
    cache.compute_if_absent(:answer) { 42 }
    assert_equal 42, cache[:answer]
  end
end
