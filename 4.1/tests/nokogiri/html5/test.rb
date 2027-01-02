# Nokogiri uses Gem::Version and Gem::Platform for version information.
require "rubygems"
require "nokogiri"

class NokogiriHtml5Test < Minitest::Test
  def test_implicit_table_body
    doc = Nokogiri::HTML5.parse("<table><tr><td>Hello</td></tr></table>")
    assert_equal "Hello", doc.at_css("table > tbody > tr > td").text
  end
end
