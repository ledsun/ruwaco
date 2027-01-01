require "concurrent/atomic/atomic_fixnum"

class AtomicFixnumTest < Minitest::Test
  def test_counter
    counter = Concurrent::AtomicFixnum.new(10)
    assert_equal 13, counter.increment(3)
    assert_equal 12, counter.decrement
    assert_equal 12, counter.value
  end
end
