require "concurrent/array"

class ConcurrentArrayTest < Minitest::Test
  def test_append_and_remove
    queue = Concurrent::Array.new
    queue << :first << :second
    assert_equal :first, queue.shift
    assert_equal [:second], queue
  end
end
