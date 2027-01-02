require "kramdown"

class KramdownFootnoteTest < Minitest::Test
  def test_footnote_and_backlink
    html = Kramdown::Document.new("Ruby[^1]\n\n[^1]: A language").to_html
    assert_includes html, '<sup id="fnref:1"><a href="#fn:1"'
    assert_includes html, '<li id="fn:1">'
    assert_includes html, "A language"
    assert_includes html, 'href="#fnref:1"'
  end
end
