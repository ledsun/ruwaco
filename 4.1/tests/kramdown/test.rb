require "kramdown"

html = Kramdown::Document.new("# Hello").to_html
raise "HTML conversion failed" unless html.include?("<h1")
