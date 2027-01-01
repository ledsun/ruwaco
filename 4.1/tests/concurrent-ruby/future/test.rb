require "concurrent/future"

class FutureTest < Minitest::Test
  def test_execute
    future = Concurrent::Future.execute { 6 * 7 }
    assert_equal 42, future.value!(5)
  end
end
