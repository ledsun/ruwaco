require "i18n"

class I18nTest < Minitest::Test
  def test_translate
    I18n.backend.store_translations(:ja, greeting: "こんにちは、%{name}さん")
    assert_equal "こんにちは、太郎さん", I18n.t(:greeting, locale: :ja, name: "太郎")
  end
end
