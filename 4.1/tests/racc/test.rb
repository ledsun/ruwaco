require "racc/grammarfileparser"

class RaccTest < Minitest::Test
  def test_parse_number
    definition = Racc::GrammarFileParser.parse(<<~GRAMMAR)
      class NumberParser
      rule
        start : NUMBER
      end
    GRAMMAR
    parser = definition.grammar.parser_class.new
    assert_equal 42, parser.yyparse([[:NUMBER, 42], [false, nil]], :each)
  end
end
