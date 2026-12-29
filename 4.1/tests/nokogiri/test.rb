# Nokogiri uses Gem::Version and Gem::Platform for version information.
require "rubygems"
require "nokogiri"

class NokogiriTest < Minitest::Test
  def test_heading
    doc = Nokogiri::HTML("<h1>Hello</h1>")
    assert_equal "Hello", doc.at_css("h1").text
  end
end
