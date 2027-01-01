require "concurrent/atomic/thread_local_var"

class ThreadLocalVarTest < Minitest::Test
  def test_temporary_value
    locale = Concurrent::ThreadLocalVar.new(:en)
    locale.bind(:ja) { assert_equal :ja, locale.value }
    assert_equal :en, locale.value
  end
end
