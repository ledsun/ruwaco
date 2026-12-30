require "date"

class DateTest < Minitest::Test
  def test_leap_day
    date = Date.iso8601("2024-02-28")
    assert_equal Date.new(2024, 2, 28), date
    assert_equal "2024-02-29", (date + 1).iso8601
    assert_equal "2024-03-01", (date + 2).iso8601
  end
end
