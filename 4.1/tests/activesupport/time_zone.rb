require "active_support"
require "active_support/time"

class ActiveSupportTest < Minitest::Test
  def test_time_zone
    zone = Time.find_zone!("Tokyo")
    assert_equal "2027-01-01 01:00 +0900", zone.at(Time.utc(2026, 12, 31, 16)).strftime("%F %R %z")
  end
end
