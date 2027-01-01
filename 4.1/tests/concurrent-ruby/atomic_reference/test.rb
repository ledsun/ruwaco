require "concurrent/atomic/atomic_reference"

class AtomicReferenceTest < Minitest::Test
  def test_compare_and_set
    reference = Concurrent::AtomicReference.new(:pending)
    assert reference.compare_and_set(:pending, :ready)
    refute reference.compare_and_set(:pending, :failed)
    assert_equal :ready, reference.get
  end
end
