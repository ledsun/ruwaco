# Nokogiri uses Gem::Version and Gem::Platform for version information.
require "rubygems"
require "nokogiri"

class NokogiriXsltTest < Minitest::Test
  def test_transform
    stylesheet = Nokogiri::XSLT(<<~XML)
      <xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
        <xsl:template match="/">
          <h1><xsl:value-of select="book/title"/></h1>
        </xsl:template>
      </xsl:stylesheet>
    XML
    result = stylesheet.transform(Nokogiri::XML("<book><title>Ruby</title></book>"))
    assert_equal "<h1>Ruby</h1>", result.root.to_xml
  end
end
