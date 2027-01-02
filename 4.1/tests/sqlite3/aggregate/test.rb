require "sqlite3"

class SQLite3AggregateTest < Minitest::Test
  def test_sum_of_squares_per_group
    SQLite3::Database.new(":memory:") do |db|
      db.create_aggregate("sum_of_squares", 1) do
        step do |function, value|
          function[:sum] ||= 0
          function[:sum] += value * value
        end

        finalize do |function|
          function.result = function[:sum]
        end
      end

      rows = db.execute(<<~SQL)
        WITH samples(category, value) AS (VALUES ('a', 3), ('a', 4), ('b', 2))
        SELECT category, sum_of_squares(value) FROM samples GROUP BY category ORDER BY category
      SQL
      assert_equal [["a", 25], ["b", 4]], rows
    end
  end
end
