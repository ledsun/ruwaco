require "parser/ruby33"

class ParserTest < Minitest::Test
  def test_assignment
    assignment = Parser::Ruby33.parse("answer = 42")
    assert_equal :lvasgn, assignment.type

    name, value = assignment.children
    assert_equal :answer, name
    assert_equal :int, value.type
    assert_equal [42], value.children
  end
end
