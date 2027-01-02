require "i18n"

class I18nLoadYamlTest < Minitest::Test
  def test_translate_from_file
    I18n.load_path = [File.join(__dir__, "ja.yml")]
    assert_equal "こんにちは、太郎さん", I18n.t(:greeting, locale: :ja, name: "太郎")
  end
end
