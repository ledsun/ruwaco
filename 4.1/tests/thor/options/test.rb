require "thor"

class ThorOptionsTest < Minitest::Test
  class CLI < Thor
    desc "repeat TEXT", "Repeat text"
    option :count, type: :numeric, default: 1
    def repeat(text)
      say text * options[:count]
    end
  end

  def test_numeric_option
    assert_output("abcabc\n") { CLI.start(%w[repeat abc --count 2]) }
  end
end
