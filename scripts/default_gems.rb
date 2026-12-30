# Inspect the guest's own default specs without activating RubyGems.
raise "unexpected Ruby" unless RUBY_VERSION == ARGV.shift && RUBY_PLATFORM == "wasm32-wasi"

require "rbconfig"
dir = File.join(RbConfig::CONFIG.fetch("rubylibprefix"), "gems",
                RbConfig::CONFIG.fetch("ruby_version"), "specifications", "default")
specs = Dir.children(dir).grep(/\.gemspec\z/).sort
abort "Missing default gem specifications" if specs.empty?
puts "RUWACO_DEFAULTS=#{specs.join(' ')}"
