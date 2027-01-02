require "prism"

class PrismLexTest < Minitest::Test
  def test_assignment_tokens
    result = Prism.lex("answer = 42")
    assert_predicate result, :success?
    tokens = result.value.map { |token, _state| [token.type, token.value] }
    assert_equal [[:IDENTIFIER, "answer"], [:EQUAL, "="], [:INTEGER, "42"]], tokens.take(3)
  end
end
