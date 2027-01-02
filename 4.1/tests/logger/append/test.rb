require "logger"
require "tmpdir"

class LoggerAppendTest < Minitest::Test
  def test_append_to_existing_file
    Dir.mktmpdir("log", __dir__) do |dir|
      path = File.join(dir, "app.log")
      File.write(path, "existing\n")
      logger = Logger.new(path)
      begin
        logger.info("hello")
      ensure
        logger.close
      end
      assert_match(/\Aexisting\n.*INFO .*hello$/, File.read(path))
    end
  end
end
