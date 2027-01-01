require "concurrent/atomic/fiber_local_var"

class FiberLocalVarTest < Minitest::Test
  def test_fiber_isolation
    locale = Concurrent::FiberLocalVar.new(:en)
    locale.value = :ja
    fiber = Fiber.new do
      Fiber.yield locale.value
      locale.value = :fr
    end

    assert_equal :en, fiber.resume
    fiber.resume
    assert_equal :ja, locale.value
  end
end
