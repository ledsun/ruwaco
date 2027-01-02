require "concurrent/executor/fixed_thread_pool"
require "concurrent/ivar"

class FixedThreadPoolTest < Minitest::Test
  def test_post
    pool = Concurrent::FixedThreadPool.new(1)
    result = Concurrent::IVar.new
    pool.post { result.set(6 * 7) }
    assert_equal 42, result.value!(5)
  ensure
    pool&.shutdown
  end
end
