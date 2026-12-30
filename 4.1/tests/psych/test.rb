require "psych"

class PsychTest < Minitest::Test
  def test_load_and_dump
    yaml = <<~YAML
      items:
        - 日本語
        - 42
        - true
    YAML
    data = { "items" => ["日本語", 42, true] }
    assert_equal data, Psych.safe_load(yaml)
    assert_equal data, Psych.safe_load(Psych.dump(data))
  end
end
