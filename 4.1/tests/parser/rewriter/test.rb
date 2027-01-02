require "parser/ruby33"
require "parser/source/tree_rewriter"

class ParserRewriterTest < Minitest::Test
  def test_replace_literal
    buffer = Parser::Source::Buffer.new("(example)", source: "answer = 41 # keep")
    assignment = Parser::Ruby33.new.parse(buffer)
    rewriter = Parser::Source::TreeRewriter.new(buffer)
    rewriter.replace(assignment.children.last.loc.expression, "42")
    assert_equal "answer = 42 # keep", rewriter.process
  end
end
