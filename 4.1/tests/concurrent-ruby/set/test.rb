require "concurrent/set"

class ConcurrentSetTest < Minitest::Test
  def test_merge
    numbers = Concurrent::Set.new([1, 2])
    numbers.merge([2, 3])
    assert_equal [1, 2, 3], numbers.to_a.sort
  end
end
