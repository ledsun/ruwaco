require "tzinfo"

class TZInfoDstTest < Minitest::Test
  def test_repeated_hour
    zone = TZInfo::Timezone.get("America/New_York")
    local = Time.utc(2025, 11, 2, 1, 30)
    assert_raises(TZInfo::AmbiguousTime) { zone.local_to_utc(local, nil) }
    assert_equal Time.utc(2025, 11, 2, 5, 30), zone.local_to_utc(local, true)
    assert_equal Time.utc(2025, 11, 2, 6, 30), zone.local_to_utc(local, false)
  end
end
