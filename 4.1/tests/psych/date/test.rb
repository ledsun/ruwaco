require "psych"
require "date"

class PsychDateTest < Minitest::Test
  def test_date_round_trip
    date = Date.new(2024, 2, 29)
    assert_equal date, Psych.safe_load(Psych.dump(date), permitted_classes: [Date])
  end
end
