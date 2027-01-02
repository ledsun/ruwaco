require "logger"
require "tmpdir"

class LoggerRotationTest < Minitest::Test
  def test_rotate_by_size
    Dir.mktmpdir("log", __dir__) do |dir|
      path = File.join(dir, "app.log")
      File.write(path, "first" * 32)
      logger = Logger.new(path, 2, 128)
      begin
        logger.info("second")
      ensure
        logger.close
      end
      assert_includes File.read("#{path}.0"), "first"
      assert_includes File.read(path), "second"
    end
  end
end
