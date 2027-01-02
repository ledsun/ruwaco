require "thor"
require "securerandom"

class ThorActionsTest < Minitest::Test
  class Generator < Thor
    include Thor::Actions
  end

  def test_create_file
    generator = Generator.new([], {}, destination_root: __dir__)
    name = "hello-#{SecureRandom.hex(8)}.txt"
    path = File.join(__dir__, name)
    generator.create_file(name, "Hello", verbose: false)
    assert_equal "Hello", File.read(path)
  ensure
    File.delete(path) if path && File.exist?(path)
  end
end
