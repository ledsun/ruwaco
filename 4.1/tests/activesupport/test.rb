require "active_support/inflector"
require "active_support/core_ext/hash/indifferent_access"
require "active_support/core_ext/object/blank"
require "active_support/core_ext/enumerable"
require "active_support/callbacks"

class ActiveSupportTest < Minitest::Test
  def test_inflector
    assert_equal "BlogPost", ActiveSupport::Inflector.camelize("blog_post")
    assert_equal "people", ActiveSupport::Inflector.pluralize("person")
  end

  def test_parameterize
    assert_equal "cafe-au-lait", ActiveSupport::Inflector.parameterize("Café au lait!")
  end

  def test_nested_indifferent_access
    params = { "user" => { name: "太郎" } }.with_indifferent_access
    assert_equal "太郎", params[:user]["name"]
    params["user"][:name] = "花子"
    assert_equal "花子", params[:user]["name"]
  end

  def test_presence
    assert_nil "　".presence
    assert_equal 0, 0.presence
  end

  def test_index_by
    posts = [{ id: 2, title: "News" }, { id: 1, title: "About" }]
    assert_equal({ 2 => posts.first, 1 => posts.last }, posts.index_by { |post| post[:id] })
  end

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
