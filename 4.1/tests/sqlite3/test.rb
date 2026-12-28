require "sqlite3"

class SQLite3Test < Minitest::Test
  def create_users(db)
    db.execute("CREATE TABLE users (name TEXT)")
  end

  def insert_user(db)
    db.execute("INSERT INTO users VALUES (?)", ["Alice"])
  end

  def assert_users(db)
    assert_equal [["Alice"]], db.execute("SELECT name FROM users")
  end

  def write_database(path)
    SQLite3::Database.new(path) do |db|
      create_users(db)
      insert_user(db)
      assert_users(db)
    end
  end

  def read_database(path)
    SQLite3::Database.new(path) { |db| assert_users(db) }
  end

  # build.sh starts separate Wasmtime processes sharing only the database file.
  phase = ENV["RUWACO_SQLITE_PHASE"] if RUBY_PLATFORM == "wasm32-wasi"
  case phase
  when "write"
    def test_write_database
      write_database("/data/users.db")
    end
  when "read"
    def test_reopen_database
      read_database("/data/users.db")
    end
  when nil
    def setup
      @db = SQLite3::Database.new(":memory:")
      create_users(@db)
    end

    def teardown
      @db.close
    end

    def test_query
      assert_equal 42, @db.get_first_value("SELECT 40 + 2")
    end

    def test_bound_parameter
      insert_user(@db)
      assert_users(@db)
    end

    def test_transaction_commits
      @db.transaction { insert_user(@db) }
      refute @db.transaction_active?
      assert_users(@db)
    end

    def test_explicit_rollback
      @db.transaction
      insert_user(@db)
      assert_users(@db)
      @db.rollback
      assert_empty @db.execute("SELECT name FROM users")
    end

    if RUBY_PLATFORM == "wasm32-wasi"
      def test_wasi_build_options
        refute SQLite3.threadsafe?
        options = @db.execute("PRAGMA compile_options").flatten
        assert_includes options, "THREADSAFE=0"
        assert_includes options, "OMIT_LOAD_EXTENSION"
      end

      def test_unmounted_directory
        assert_raises(SQLite3::CantOpenException) do
          SQLite3::Database.new("/data/users.db") { flunk "Unexpected access to /data" }
        end
      end
    else
      require "tmpdir"

      def test_reopen_database
        Dir.mktmpdir do |dir|
          path = File.join(dir, "users.db")
          write_database(path)
          read_database(path)
        end
      end
    end
  else
    raise "Unknown SQLite test phase"
  end
end
