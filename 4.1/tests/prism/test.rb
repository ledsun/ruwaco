require "prism"

class PrismTest < Minitest::Test
  def test_assignment
    result = Prism.parse("answer = 42")
    assert_predicate result, :success?

    assignment = result.value.statements.body.fetch(0)
    assert_instance_of Prism::LocalVariableWriteNode, assignment
    assert_equal :answer, assignment.name
    assert_equal 42, assignment.value.value
  end
end
