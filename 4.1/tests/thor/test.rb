require "thor"

raise unless Thor::Util.snake_case("HelloWorld") == "hello_world"
