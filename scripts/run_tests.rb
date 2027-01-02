require "bundler"
require "digest"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require "toml-rb"

ROOT = File.expand_path("..", __dir__)
Dir.chdir(ROOT)
WORK = "#{ROOT}/.work"
FileUtils.mkdir_p(WORK)
MINOR = "4.1"
SO_PATTERN = "**/*.so"
ENVIRONMENTS = TomlRB.load_file("#{MINOR}/environments.toml")

MINITEST = Gem.loaded_specs.fetch("minitest")

class GuestBootError < StandardError; end

def command(stage, *args, dir: ROOT, env: {}, seconds: 300)
  puts "== #{stage}"
  output, status = Open3.capture2e(env, "timeout", "-k", "5", seconds.to_s, *args, chdir: dir)
  puts output
  return output if status.success?
  if stage == "wasm" && status.exitstatus == 1
    case output.lines.last&.strip
    when "RUWACO_EXIT=1" then return nil
    when "RUWACO_BOOT_ERROR=1" then raise GuestBootError, "Wasm test runner failed to start"
    end
  end

  abort "#{stage} failed (#{status})"
end

def check_versions(config)
  c = config
  abort "Wrong Minitest" unless MINITEST.version.to_s == c.fetch("minitest")
  abort "Wrong host Ruby" unless RUBY_VERSION == c.fetch("ruby") && RUBY_PLATFORM == c.fetch("host")
  abort "Wrong Bundler" unless Bundler::VERSION == c.fetch("bundler")
  if c.fetch("runtime") == "chromium"
    %w[playwright @bjorn3/browser_wasi_shim].each do |package|
      version = JSON.parse(File.read("node_modules/#{package}/package.json")).fetch("version")
      abort "Wrong #{package}" unless version == c.fetch(File.basename(package))
    end
  else
    version = command("runtime", c.fetch("runtime"), "--version")
    abort "Wrong runtime" unless version.split.take(2) == c.values_at("runtime", "version")
  end
end

def npm_binary(config)
  File.join("node_modules", config.fetch("artifact"), config.fetch("binary"))
end

def prepare(c, temp)
  check_versions(c)
  if c.fetch("source") == "npm"
    [c.fetch("artifact"), "@ruby/wasm-wasi"].each do |package|
      version = JSON.parse(File.read("node_modules/#{package}/package.json")).fetch("version")
      abort "Wrong #{package}" unless version == c.fetch("ruby_wasm")
    end
    binary = npm_binary(c)
    abort "Wasm checksum mismatch" unless Digest::SHA256.file(binary).hexdigest == c.fetch("sha256")
    puts "== #{binary}"
    return
  end
  archive = "#{WORK}/#{c.fetch("sha256")}.tar.gz"
  unless File.file?(archive)
    url = "https://github.com/ruby/ruby.wasm/releases/download/#{c.fetch("ruby_wasm")}/#{c.fetch("artifact")}"
    command("download", "curl", "-fsSL", "--retry", "3", url, "-o", "#{temp}/ruby.tar.gz")
    abort "Download checksum mismatch" unless Digest::SHA256.file("#{temp}/ruby.tar.gz").hexdigest == c.fetch("sha256")
    FileUtils.mv("#{temp}/ruby.tar.gz", archive)
  end
  abort "Archive checksum mismatch" unless Digest::SHA256.file(archive).hexdigest == c.fetch("sha256")
  command("extract", "tar", "xzf", archive, "-C", temp, "--strip-components=1")
end

def test_files(dir)
  tests = Dir.glob(["test.rb", "*/test.rb"], base: dir).select { |path| File.file?(File.join(dir, path)) }
  abort "No tests in #{dir}" if tests.empty?
  tests.each do |path|
    abort "Invalid feature: #{path}" unless path.match?(%r{\A(?:[\w-]+/)?test\.rb\z})
  end
  tests
end

def test_path(test, file)
  test.delete_suffix("test.rb") + file
end

def test_gemfile(dir, test)
  local = test_path(test, "Gemfile")
  File.file?(File.join(dir, local)) ? local : "Gemfile"
end

def fingerprint(dir, test = "test.rb")
  gemfile = test_gemfile(dir, test)
  files = [gemfile, "#{gemfile}.lock", test]
  extra = test_path(test, "include/Gemfile")
  if File.file?("#{dir}/#{extra}")
    files << extra
    files << "#{extra}.lock" if File.file?("#{dir}/#{extra}.lock")
  end
  build = test_path(test, "build.sh")
  files << build if File.file?("#{dir}/#{build}")
  files.to_h do |file|
    [file, Digest::SHA256.file("#{dir}/#{file}").hexdigest]
  end
end

def record(dir, name, version, id, result, test = "test.rb", additions: [])
  file = File.join(dir, test_path(test, "results.toml"))
  entries = File.exist?(file) ? TomlRB.load_file(file).fetch("results") : []
  row = { "gem" => name, "version" => version, "environment" => id,
          "result" => result,
          "sha256" => fingerprint(dir, test) }
  row["exclude"] = [SO_PATTERN] if result == "pack-exclude"
  if result == "pack-include"
    abort "Missing included gems" if additions.empty?
    row["include"] = additions
  end
  key = %w[gem version environment]
  previous, entries = entries.partition { |old| old.values_at(*key) == row.values_at(*key) }
  build = test_path(test, "build.sh")
  if result == "fail"
    prior = previous.find { |old| old["sha256"] == row["sha256"] }
    if prior && prior["result"] == "need-build" && row["sha256"].key?(build)
      row["result"] = "need-build"
    elsif prior && prior["result"] == "fail" && prior["reason"]
      row["reason"] = prior["reason"]
    end
  end
  if row["result"] == "need-build"
    abort "Missing #{build}" unless row["sha256"].key?(build)
    row["build"] = build
  end
  entries << row
  File.write(file, TomlRB.dump("results" => entries.sort_by { |r| r.values_at(*key) }))
  puts "#{name} #{version} #{id} #{test} #{row.fetch("result")}"
end

SPECS = <<~'RUBY'
  require "json"
  specs = Bundler.load.specs.reject { |s| s.name == "bundler" }
  dependencies = Bundler.load.dependencies
  targets = dependencies.reject { |dep| dep.groups == [:support] }.map(&:name)
  abort "Expected one matching gem" unless ARGV[1] == "include" || targets == ARGV
  target = Gem.loaded_specs.fetch(ARGV.first)
  puts JSON.generate([target.version.to_s, target.full_gem_path,
                      specs.flat_map { |s| s.raw_require_paths.map { |p| File.join(s.full_gem_path, p) } },
                      specs.to_h { |s| [s.name, s.version.to_s] }, dependencies.map(&:name).sort])
RUBY

def install_bundle(dir, gems, gemfile = "Gemfile")
  env = { "BUNDLE_PATH" => gems, "BUNDLE_FORCE_RUBY_PLATFORM" => "true",
          "BUNDLE_IGNORE_CONFIG" => "1", "BUNDLE_GEMFILE" => "#{dir}/#{gemfile}" }
  lock = "#{dir}/#{gemfile}.lock"
  original = File.binread(lock) if File.file?(lock)
  env["BUNDLE_FROZEN"] = original ? "true" : "false"
  bundle = lambda do |stage, *args|
    command(stage, "bundle", *args, dir: dir, env: env)
  end
  bundle.call("dependencies", "install")
  abort "Bundler changed #{lock}" if original && File.binread(lock) != original
  env["BUNDLE_FROZEN"] = "true"
  bundle
end

def bundle_specs(bundle, name, expanded: false)
  args = [name]
  args << "include" if expanded
  JSON.parse(bundle.call("specs", "exec", "ruby", "-e", SPECS, *args))
end

def default_specs(config, temp)
  args = ["--disable-gems", "/scripts/default_gems.rb", config.fetch("ruby")]
  cmd = runtime_command(config, temp, [["/scripts", "#{ROOT}/scripts"]], args)
  output = command("default gems", *cmd, seconds: config.fetch("timeout_seconds"))
  line = output.lines.find { |s| s.start_with?("RUWACO_DEFAULTS=") }
  abort "Missing default gem inventory" unless line
  line.delete_prefix("RUWACO_DEFAULTS=").split
end

def builtin_candidate?(defaults, name, version)
  # Minitest is supplied by the harness, so it cannot prove its own availability.
  name != "minitest" && defaults.include?("#{name}-#{version}.gemspec")
end

def bundle_mount(config)
  # The npm binary embeds /bundle. Keep external gems outside that tree.
  config.fetch("source") == "npm" ? "/gems" : "/bundle"
end

def load_paths(config, gems, paths)
  mount = bundle_mount(config)
  paths.map do |path|
    abort "Unexpected gem location: #{path}" unless path.start_with?("#{gems}/")
    "-I#{path.sub(gems, mount)}"
  end
end

def check_additions(original, expanded, additions)
  abort "Include bundle changed existing gems" unless expanded.slice(*original.keys) == original
  added = expanded.keys - original.keys
  abort "Expected new gems in include/Gemfile" if additions.empty? || !(additions - added).empty?
end

def run(name, id, config, temp, defaults)
  abort "Invalid gem name" unless name.match?(/\A[\w-][\w.-]*\z/)
  dir = "#{ROOT}/#{MINOR}/tests/#{name}"
  test_files(dir).group_by { |test| test_gemfile(dir, test) }.each do |gemfile, tests|
    run_bundle(name, id, config, temp, defaults, dir, gemfile, tests)
  end
end

def run_bundle(name, id, config, temp, defaults, dir, gemfile, tests)
  gems = gemfile == "Gemfile" ? "#{WORK}/#{name}" : "#{WORK}/features/#{name}/#{File.dirname(gemfile)}"
  bundle = install_bundle(dir, gems, gemfile)
  version, target, paths, original, direct = bundle_specs(bundle, name)
  # Exercise the target installation itself for the minitest experiment.
  if name == "minitest" && version != config.fetch("minitest")
    abort "Minitest experiment must match the environment version"
  end
  framework = File.join(name == "minitest" ? target : MINITEST.full_gem_path, "lib")
  includes = load_paths(config, gems, paths)
  builtin = builtin_candidate?(defaults, name, version)
  packed = nil
  tests.each do |test|
    puts "== #{name}/#{test}"
    inputs = fingerprint(dir, test)
    bundle.call("native", "exec", "ruby", "-I#{framework}", "#{ROOT}/scripts/runner.rb", "./#{test}")
    guest = lambda do |bundle_dir, flags, wasm = nil|
      command("wasm", *guest_command(config, temp, dir, framework, bundle_dir, flags, test, packed: wasm),
              seconds: config.fetch("timeout_seconds"))
    end
    result = wasm_result(gems, builtin: builtin) do |path, exclude|
      packed ||= pack_bundle(config, temp, gems, name) if exclude
      guest.call(path, includes, exclude ? packed : nil)
    end
    additions = []
    extra = test_path(test, "include/Gemfile")
    if result == "fail" && inputs.key?(extra)
      puts "== retry with #{extra}"
      expanded = "#{WORK}/include/#{name}/#{extra}"
      retry_bundle = install_bundle(dir, expanded, extra)
      _, _, extra_paths, versions, expanded_direct = bundle_specs(retry_bundle, name, expanded: true)
      additions = expanded_direct - direct
      check_additions(original, versions, additions)
      inputs["#{extra}.lock"] ||= Digest::SHA256.file("#{dir}/#{extra}.lock").hexdigest
      if guest.call(expanded, load_paths(config, expanded, extra_paths))
        result = "pack-include"
      end
    end
    abort "Inputs changed during test" unless inputs == fingerprint(dir, test)
    record(dir, name, version, id, result, test, additions: additions)
  end
end

def wasm_result(gems, builtin: false)
  if builtin
    puts "== testing the matching default gem without the experiment bundle"
    return "builtin" if yield nil
  end
  # Only the unfiltered bundle can be retried after a runner startup error.
  begin
    return "pass" if yield gems
  rescue GuestBootError => boot_error
    # Retry below if the bundle contains native extensions.
  end

  unless Dir.glob(SO_PATTERN, base: gems, flags: File::FNM_DOTMATCH).any? { |path| File.file?(File.join(gems, path)) }
    raise boot_error if boot_error
    return "fail"
  end

  yield(gems, true) ? "pack-exclude" : "fail"
end

def runtime_binary(config, temp)
  config.fetch("source") == "npm" ? npm_binary(config) : File.join(temp, config.fetch("binary"))
end

def pack_bundle(config, temp, gems, name)
  output = File.join(temp, "#{name}.wasm")
  command("pack --exclude #{SO_PATTERN}", "bundle", "exec", "rbwasm", "pack", runtime_binary(config, temp),
          "--dir", "#{gems}::#{bundle_mount(config)}", "--exclude", SO_PATTERN, "-o", output)
  output
end

def guest_command(config, temp, dir, framework, gems, includes, test = "test.rb", packed: nil)
  includes = [] unless gems
  args = ["--disable-gems", "-I/minitest", *includes, "/scripts/guest.rb", config.fetch("ruby"), test]
  mounts = [["/test", dir], ["/minitest", framework], ["/scripts", "#{ROOT}/scripts"]]
  return runtime_command(config, temp, mounts, args, packed) if packed
  if config.fetch("runtime") == "chromium"
    includes.each do |flag|
      path = flag.delete_prefix("-I")
      host = path.sub("/gems", gems)
      mounts << [path, host] if File.directory?(host)
    end
  elsif gems
    mounts << ["/bundle", gems]
  end
  runtime_command(config, temp, mounts, args)
end

def runtime_command(config, temp, mounts, args, wasm = runtime_binary(config, temp))
  if config.fetch("runtime") == "chromium"
    ["node", "scripts/chromium.mjs", config.fetch("version"), wasm, JSON.generate(mounts), "--npm", *args]
  else
    mounts << ["/usr", "#{temp}/usr"]
    dirs = mounts.flat_map { |guest, host| ["--dir", "#{host}::#{guest}"] }
    [config.fetch("runtime"), *dirs, wasm, *args]
  end
end

# Compare older revisions using the same distribution fields as the current file.
def normalize_environment(config)
  return config if config.key?("source")

  target = config.fetch("target")
  profile = config.fetch("profile")
  config.except("target", "profile").merge(
    "source" => "github-release", "artifact" => "ruby-#{MINOR}-#{target}-#{profile}.tar.gz",
    "binary" => "usr/local/bin/ruby", "stdlib" => "mounted"
  )
end

def compatible_environments?(old, current)
  # Only the retired WASI-based Chromium environment may disappear during migration.
  old.all? do |id, config|
    next true if id == "chromium-a" && config.key?("target") && !current.key?(id)

    normalize_environment(config) == current[id]
  end
end

def plan
  names = Dir["#{MINOR}/tests/*/"].map { |dir| File.basename(dir) }
  return ENVIRONMENTS.keys.to_h { |id| [id, ARGV.empty? ? names : ARGV] } unless ENV["BASE_SHA"]

  base = ENV.fetch("BASE_SHA")
  abort "Invalid base" unless base.match?(/\A[0-9a-f]{40}\z/)
  changed = command("changes", "git", "diff", "--no-renames", "--name-only", base, "HEAD").lines.map(&:chomp)
  path = "#{MINOR}/environments.toml"
  old = if changed.include?(path) && !command("tree", "git", "ls-tree", base, path).empty?
          TomlRB.parse(command("previous environments", "git", "show", "#{base}:#{path}"))
        elsif changed.include?(path)
          {}
        else
          ENVIRONMENTS
        end
  abort "Existing environments are immutable" unless compatible_environments?(old, ENVIRONMENTS)
  all = changed.any? { |p| p.match?(%r{\A(scripts/(?!generate_csv.rb)|package(?:-lock)?\.json|Gemfile|\.github/workflows/)}) }
  affected = names.select { |name| changed.any? { |p| p.start_with?("#{MINOR}/tests/#{name}/") } }
  ENVIRONMENTS.keys.to_h { |id| [id, all || !old.key?(id) ? names : affected] }
end

return unless $PROGRAM_NAME == __FILE__

ENVIRONMENTS.fetch(ENV["RUWACO_ENV"]) if ENV["RUWACO_ENV"]
$stdout.sync = true
Bundler.with_unbundled_env do
  plan.each do |id, names|
    next if names.empty? || (ENV["RUWACO_ENV"] && id != ENV["RUWACO_ENV"])

    config = ENVIRONMENTS.fetch(id)
    Dir.mktmpdir do |temp|
      prepare(config, temp)
      defaults = default_specs(config, temp)
      names.each { |name| run(name, id, config, temp, defaults) }
    end
  end
end
require_relative "generate_csv"
File.binwrite("#{MINOR}/gems.csv", Results.generate(MINOR))
