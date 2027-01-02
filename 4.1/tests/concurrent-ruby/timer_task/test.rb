require "concurrent/timer_task"
require "concurrent/ivar"

class TimerTaskTest < Minitest::Test
  def test_immediate_execution
    result = Concurrent::IVar.new
    task = Concurrent::TimerTask.new(run_now: true, execution_interval: 60) do
      result.try_set(42)
    end
    task.execute
    assert_equal 42, result.value!(5)
  ensure
    task&.shutdown
  end
end
