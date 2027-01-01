require "concurrent/map"

class ConcurrentRubyTest < Minitest::Test
  def test_map
    map = Concurrent::Map.new
    map[:count] = 1
    assert_equal 1, map[:count]
    map.compute_if_present(:count) { |value| value + 1 }
    assert_equal 2, map[:count]
  end
end
