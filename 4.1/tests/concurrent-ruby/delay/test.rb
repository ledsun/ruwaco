require "concurrent/delay"

class DelayTest < Minitest::Test
  def test_evaluates_once_on_demand
    calls = 0
    delay = Concurrent::Delay.new { calls += 1 }
    assert_equal 0, calls
    assert_equal 1, delay.value
    assert_equal 1, delay.value
  end
end
