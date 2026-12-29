require "rexml/document"

class REXMLTest < Minitest::Test
  def test_parse_book
    document = REXML::Document.new('<book id="42"><title>Ruby &amp; Wasm</title></book>')

    assert_equal "42", document.root.attributes["id"]
    assert_equal "Ruby & Wasm", document.elements["book/title"].text
  end
end
