require "concurrent/ivar"

class IVarTest < Minitest::Test
  def test_single_assignment
    result = Concurrent::IVar.new
    result.set(42)
    refute result.try_set(99)
    assert_equal 42, result.value!
  end
end
