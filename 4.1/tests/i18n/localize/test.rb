require "i18n"
require "date"

class I18nLocalizeTest < Minitest::Test
  def test_localize_date
    I18n.backend.store_translations(:ja, date: { formats: { short: "%m月%d日" } })
    assert_equal "02月29日", I18n.l(Date.new(2024, 2, 29), locale: :ja, format: :short)
  end
end
