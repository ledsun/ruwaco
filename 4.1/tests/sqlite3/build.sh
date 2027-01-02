#!/usr/bin/env bash
set -euo pipefail

test_dir=$(cd "$(dirname "$0")" && pwd)
gem_dir=$(cd "$(dirname "$(realpath "$0")")" && pwd)
root=$(cd "$gem_dir/../../.." && pwd)
minitest=$(cd "$root" && bundle info --path minitest)
mkdir -p "$root/.work"
work=$(mktemp -d "$root/.work/sqlite3-wasi.XXXXXXXX")
echo "Build directory: $work"
cd "$work"
ruby -e 'abort "Expected Ruby 4.1.0 on Linux x64" unless RUBY_VERSION == "4.1.0" && RUBY_PLATFORM == "x86_64-linux"'
[[ $(wasmtime --version) == "wasmtime 30.0.2 "* ]] || { echo "Expected Wasmtime 30.0.2" >&2; exit 1; }

unset WASI_SDK_PATH RUBY_WASM_EXPERIMENTAL_DYNAMIC_LINKING RUBY_WASM_EXPERIMENTAL_COMPONENT_MODEL
unset RUBY_WASM_ADDITIONAL_EXTS CONFIGURE_ARGS
export BUNDLE_GEMFILE="$work/Gemfile" BUNDLE_FORCE_RUBY_PLATFORM=true BUNDLE_IGNORE_CONFIG=1
cp "$gem_dir/Gemfile.lock" .
cat > Gemfile <<'GEMS'
source "https://rubygems.org"
gem "sqlite3", "= 2.12.0"
gem "mini_portile2", "= 2.8.9"
gem "ruby_wasm", "= 2.11.3"
gem "logger", "= 1.7.0"
GEMS
bundle _4.1.4_ install
archive="$(bundle _4.1.4_ info --path sqlite3)/ports/archives/sqlite-autoconf-3550000.tar.gz"
echo "1d9c4569215c99f8e8e1c4a8aa405a89105de45bb1ce010a6bfba9dfa74049e8  $archive" | sha256sum -c -
tar xf "$archive" sqlite-autoconf-3550000/sqlite3.{c,h}

# rbwasm normally runs extconf before libruby-static.a exists. Run the
# preparation stages of ruby_wasm 2.11.3 first so mkmf can link its probes.
bundle _4.1.4_ exec ruby -rfileutils -rruby_wasm -rruby_wasm/cli <<'RUBY'
config = RubyWasm::CLI.build_config_aliases(Dir.pwd).fetch("4.1")
config.update(target: "wasm32-unknown-wasip1", suffix: "-full",
              default_exts: config.fetch(:all_default_exts))
pack = RubyWasm::Packager.new(Dir.pwd, config, Bundler.definition)
build = RubyWasm::Packager::Core::StaticLinking.new(pack).derive_build
cross = build.crossruby
ext = cross.user_exts.fetch(0).product_build_dir(cross)
executor = RubyWasm::BuildExecutor.new
Bundler.with_unbundled_env do
  FileUtils.mkdir_p([cross.dest_dir, cross.build_dir, ext, "sqlite/lib", "sqlite/include"])
  build.toolchain.install(executor)
  openssl = RubyWasm::OpenSSLProduct.new(File.expand_path("build"), build.target, build.toolchain)
  [build.source, build.baseruby, build.libyaml, build.zlib, openssl, build.wasi_vfs].each do |product|
    product.build(executor)
  end
  cross.configure(executor)
  executor.system "make", "-C", cross.build_dir, "-j#{executor.process_count}", "libruby-static.a"
  File.symlink("#{cross.build_dir}/libruby-static.a", "sqlite/lib/libruby-static.a")

  # Compile only the SQLite amalgamation. The gem's configure/make also
  # builds the CLI, which needs signals and getrusage, unavailable on WASI.
  # SQLite 3.55.0 detects __wasi__ itself.
  FileUtils.cp("sqlite-autoconf-3550000/sqlite3.h", "sqlite/include")
  executor.system build.toolchain.cc, "-c", "sqlite-autoconf-3550000/sqlite3.c", "-o", "sqlite/sqlite3.o"
  executor.system build.toolchain.ar, "rcs", "sqlite/lib/libsqlite3.a", "sqlite/sqlite3.o"
  # ruby_wasm 2.11.3 only collects archives in the extension build directory,
  # so list the external libsqlite3.a explicitly.
  File.write("#{ext}/link.filelist", "#{ext}/sqlite3_native.a\n#{Dir.pwd}/sqlite/lib/libsqlite3.a\n")
end
RUBY

# Keep host pkg-config metadata out of the WASI checks.
PKG_CONFIG_LIBDIR="$work/sqlite/lib/pkgconfig" \
CONFIGURE_ARGS="--enable-system-libraries --with-sqlite3-dir=$work/sqlite" \
  bundle _4.1.4_ exec rbwasm build --ruby-version 4.1 --target wasm32-unknown-wasip1 --build-profile full -o ruby.wasm
echo "Wasm: $work/ruby.wasm"
run_guest() {
  timeout -k 5 180 wasmtime --dir "$test_dir::/test" --dir "$root/scripts::/scripts" \
    --dir "$minitest/lib::/minitest" "$@" ruby.wasm --disable-gems -I/minitest \
    -r/bundle/setup.rb /scripts/guest.rb 4.1.0
}

run_guest
if [[ "$test_dir" != "$gem_dir" ]]; then exit 0; fi
mkdir data
run_guest --dir data::/data --env RUWACO_SQLITE_PHASE=write
test -s data/users.db
run_guest --dir data::/data --env RUWACO_SQLITE_PHASE=read
