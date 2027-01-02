require "active_support"
require "tmpdir"

class ActiveSupportFileStoreTest < Minitest::Test
  def test_read_from_another_store
    Dir.mktmpdir("cache", __dir__) do |dir|
      cache = ActiveSupport::Cache::FileStore.new(dir)
      assert cache.write("count", 42)
      assert_equal 42, ActiveSupport::Cache::FileStore.new(dir).read("count")
      assert cache.delete("count")
      assert_nil cache.read("count")
    end
  end
end
