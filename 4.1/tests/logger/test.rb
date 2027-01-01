require "logger"
require "stringio"

class LoggerTest < Minitest::Test
  def test_log_to_stringio
    output = StringIO.new
    logger = Logger.new(output, level: Logger::INFO)
    logger.debug("hidden")
    logger.info("hello")
    assert_equal 1, output.string.lines.size
    assert_match(/INFO .*hello$/, output.string)
  end
end
