require "concurrent/promises"

class PromisesImmediateTest < Minitest::Test
  def test_chain
    future = Concurrent::Promises.future_on(:immediate) { 6 }
    result = future.then { |value| value * 7 }
    assert_equal 42, result.value!(5)
  end
end
