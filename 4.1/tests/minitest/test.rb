require "minitest/autorun"

class FailureProbe < Minitest::Test
  def self.run_order = :alpha

  def test_1_failure
    flunk "intentional failure"
  end

  def test_2_continues
    assert_equal 4, 2 + 2
  end
end

# Only run this suite with the local reporter below.
Minitest::Runnable.runnables.delete(FailureProbe)

class AutorunTest < Minitest::Test
  def setup
    @values = [1, 2]
  end

  def test_results
    assert_equal 3, @values.sum
    assert_raises(IndexError) { @values.fetch(2) }

    cases = []
    reporter = Minitest::StatisticsReporter.new
    reporter.define_singleton_method(:record) do |result|
      cases << result
      super(result)
    end

    reporter.start
    FailureProbe.run_suite(reporter)
    reporter.report

    refute reporter.passed?
    assert_equal 1, reporter.failures
    assert_equal 0, reporter.errors
    assert_equal %w[test_1_failure test_2_continues], cases.map(&:name)
    assert_equal [1, 1], cases.map(&:assertions)
    assert_instance_of Minitest::Assertion, cases.first.failure
    assert_equal "intentional failure", cases.first.failure.message
    assert cases.last.passed?
  end

  def teardown
    @values.clear
    self.class.completed << name
  end

  def self.completed = (@completed ||= [])
end

Minitest.after_run do
  raise "autorun or teardown failed" unless AutorunTest.completed == ["test_results"]
end
