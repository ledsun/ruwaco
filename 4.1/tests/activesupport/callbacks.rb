require "active_support/callbacks"

class ActiveSupportTest < Minitest::Test
  def test_callback_order
    events = []
    model = Class.new do
      include ActiveSupport::Callbacks
      define_callbacks :save
      set_callback(:save, :before) { events << :before }
      set_callback(:save, :after) { events << :after }
    end
    model.new.run_callbacks(:save) { events << :save }
    assert_equal [:before, :save, :after], events
  end
end
