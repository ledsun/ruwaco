require "active_support"
require "active_support/core_ext/hash/conversions"

class ActiveSupportXmlTest < Minitest::Test
  def test_from_xml
    xml = '<item><count type="integer">42</count></item>'
    assert_equal({ "item" => { "count" => 42 } }, Hash.from_xml(xml))
  end
end
