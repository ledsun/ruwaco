require "concurrent/future"

class FutureImmediateTest < Minitest::Test
  def test_execute
    future = Concurrent::Future.execute(executor: :immediate) { 6 * 7 }
    assert_equal 42, future.value!(5)
  end
end
