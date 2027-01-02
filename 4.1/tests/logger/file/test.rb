require "logger"
require "tmpdir"

class LoggerFileTest < Minitest::Test
  def test_write_file
    Dir.mktmpdir("log", __dir__) do |dir|
      path = File.join(dir, "app.log")
      logger = Logger.new(path)
      begin
        logger.info("hello")
      ensure
        logger.close
      end
      assert_match(/INFO .*hello$/, File.read(path))
    end
  end
end
