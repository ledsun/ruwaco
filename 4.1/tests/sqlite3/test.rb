require "sqlite3"

class SQLite3Test < Minitest::Test
  def test_query
    SQLite3::Database.new(":memory:") do |db|
      assert_equal 42, db.get_first_value("SELECT 40 + 2")
    end
  end
end
