require "active_support"

class ActiveSupportTest < Minitest::Test
  def test_notifications
    events = []
    listener = ->(event) { events << [event.name, event.payload[:id]] }
    ActiveSupport::Notifications.subscribed(listener, "save.post") do
      ActiveSupport::Notifications.instrument("save.post", id: 42)
    end
    assert_equal [["save.post", 42]], events
  end
end
