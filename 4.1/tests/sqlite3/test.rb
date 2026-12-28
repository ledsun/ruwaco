require "sqlite3"

SQLite3::Database.new(":memory:") do |db|
  raise unless db.get_first_value("SELECT 40 + 2") == 42
end
