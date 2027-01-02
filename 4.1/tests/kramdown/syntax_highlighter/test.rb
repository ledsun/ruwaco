require "kramdown"

class KramdownSyntaxHighlighterTest < Minitest::Test
  def test_highlight_ruby_keywords
    markdown = "~~~ ruby\ndef hello; end\n~~~"
    html = Kramdown::Document.new(markdown, syntax_highlighter: :rouge).to_html
    assert_includes html, '<span class="k">def</span>'
    assert_includes html, '<span class="nf">hello</span>'
  end
end
