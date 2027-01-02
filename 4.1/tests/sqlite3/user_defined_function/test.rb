require "sqlite3"

class SQLite3UserDefinedFunctionTest < Minitest::Test
  def test_call_ruby_function
    SQLite3::Database.new(":memory:") do |db|
      db.create_function("ruby_reverse", 1) do |function, text|
        function.result = text.reverse
      end
      assert_equal "本日", db.get_first_value("SELECT ruby_reverse(?)", ["日本"])
    end
  end
end
