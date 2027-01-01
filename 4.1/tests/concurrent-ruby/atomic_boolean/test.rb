require "concurrent/atomic/atomic_boolean"

class AtomicBooleanTest < Minitest::Test
  def test_flag_transitions
    updated = Concurrent::AtomicBoolean.new(false)
    assert updated.make_true
    refute updated.make_true
    assert updated.make_false
    refute updated.value
  end
end
