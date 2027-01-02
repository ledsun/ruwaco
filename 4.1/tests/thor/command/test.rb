require "thor"

class ThorCommandTest < Minitest::Test
  class CLI < Thor
    desc "hello NAME", "Greet someone"
    def hello(name)
      say "Hello, #{name}!"
    end
  end

  def test_dispatch
    assert_output("Hello, Ruby!\n") { CLI.start(%w[hello Ruby]) }
  end
end
