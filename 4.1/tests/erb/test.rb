require "erb"

class ErbTest < Minitest::Test
  def test_render
    template = ERB.new("<%= items.join(', ') %>")
    assert_equal "Ruby, Wasm", template.result_with_hash(items: %w[Ruby Wasm])
  end
end
