require "nokogiri"

doc = Nokogiri::HTML("<h1>Hello</h1>")
raise unless doc.at_css("h1").text == "Hello"
