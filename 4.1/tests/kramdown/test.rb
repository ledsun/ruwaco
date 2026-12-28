require "kramdown"

class KramdownTest < Minitest::Test
  def test_heading
    html = Kramdown::Document.new("# Hello").to_html
    assert_includes html, "<h1"
  end
end
