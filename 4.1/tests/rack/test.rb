require "rack"

raise unless Rack::Utils.parse_query("q=hello+world") == { "q" => "hello world" }
