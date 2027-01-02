# Nokogiri uses Gem::Version and Gem::Platform for version information.
require "rubygems"
require "nokogiri"

class NokogiriXmlTest < Minitest::Test
  def test_xpath
    doc = Nokogiri::XML("<items><item id='1'>Ruby</item><item id='2'>Wasm</item></items>")
    assert_equal "Wasm", doc.at_xpath("/items/item[@id='2']").text
  end
end
