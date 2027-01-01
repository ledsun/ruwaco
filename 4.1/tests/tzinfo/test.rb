require "tzinfo"

class TZInfoTest < Minitest::Test
  def test_tokyo_time
    zone = TZInfo::Timezone.get("Asia/Tokyo")
    local = zone.utc_to_local(Time.utc(2026, 12, 31, 16))
    assert_equal "2027-01-01 01:00 +0900", local.strftime("%F %R %z")
  end
end
