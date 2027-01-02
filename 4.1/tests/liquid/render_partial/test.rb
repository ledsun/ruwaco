require "liquid"

class LiquidRenderPartialTest < Minitest::Test
  def test_render_partial
    template = Liquid::Template.parse("{% render 'greeting', name: 'Ruby' %}")
    files = Liquid::LocalFileSystem.new(__dir__)
    assert_equal "Hello, Ruby!\n", template.render!({}, registers: { file_system: files })
  end
end
