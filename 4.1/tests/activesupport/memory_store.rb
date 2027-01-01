require "active_support"

class ActiveSupportTest < Minitest::Test
  def test_memory_cache
    cache = ActiveSupport::Cache::MemoryStore.new
    cache.write("count", 3)
    assert_equal 3, cache.fetch("count") { 0 }
    cache.delete("count")
    assert_nil cache.read("count")
  end
end
