#!/usr/bin/env bash
set -euo pipefail

test_dir=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$test_dir/../../.." && pwd)
minitest=$(cd "$root" && bundle info --path minitest)
mkdir -p "$root/.work"
work=$(mktemp -d "$root/.work/nokogiri-wasi.XXXXXXXX")
echo "Build directory: $work"
cd "$work"
ruby -e 'abort "Expected Ruby 4.1.0 on Linux x64" unless RUBY_VERSION == "4.1.0" && RUBY_PLATFORM == "x86_64-linux"'
[[ $(wasmtime --version) == "wasmtime 30.0.2 "* ]] || { echo "Expected Wasmtime 30.0.2" >&2; exit 1; }

unset WASI_SDK_PATH RUBY_WASM_EXPERIMENTAL_DYNAMIC_LINKING RUBY_WASM_EXPERIMENTAL_COMPONENT_MODEL
unset RUBY_WASM_ADDITIONAL_EXTS CONFIGURE_ARGS
export BUNDLE_GEMFILE="$work/Gemfile" BUNDLE_FORCE_RUBY_PLATFORM=true BUNDLE_IGNORE_CONFIG=1
cp "$test_dir/Gemfile.lock" .
cat > Gemfile <<'GEMS'
source "https://rubygems.org"
gem "nokogiri", "= 1.20.0", path: "nokogiri-1.20.0"
gem "racc", "= 1.8.1", path: "racc-1.8.1"
gem "mini_portile2", "= 2.8.9"
gem "ruby_wasm", "= 2.11.1"
gem "logger", "= 1.7.0"
GEMS

# Keep the custom extconf and Racc's Ruby-only fallback local to this build.
for package in nokogiri-1.20.0 racc-1.8.1; do
  curl -fsSL --retry 3 "https://rubygems.org/gems/$package.gem" -o "$package.gem"
  checksum=$(awk -v name="${package%-*}" -v version="(${package##*-})" \
    '$1 == name && $2 == version && $3 ~ /^sha256=/ {print substr($3, 8)}' Gemfile.lock)
  echo "$checksum  $package.gem" | sha256sum -c -
  gem unpack "$package.gem"
  ruby -rrubygems/package -e '
    spec = Gem::Package.new(ARGV.fetch(0)).spec
    spec.extensions.clear if spec.name == "racc"
    File.write("#{spec.full_name}/#{spec.name}.gemspec", spec.to_ruby)
  ' "$package.gem"
done
bundle _4.1.4_ install

# Install the same WASI SDK that rbwasm will use for Ruby.
bundle _4.1.4_ exec ruby -rfileutils -rruby_wasm -rruby_wasm/cli <<'RUBY'
config = RubyWasm::CLI.build_config_aliases(Dir.pwd).fetch("4.1")
config.update(target: "wasm32-unknown-wasip1", suffix: "-full",
              default_exts: config.fetch(:all_default_exts))
pack = RubyWasm::Packager.new(Dir.pwd, config, Bundler.definition)
build = RubyWasm::Packager::Core::StaticLinking.new(pack).derive_build
Bundler.with_unbundled_env { build.toolchain.install(RubyWasm::BuildExecutor.new) }
File.write("sdk-bin", File.dirname(build.toolchain.cc))
RUBY

prefix="$work/ports"
nokogiri="$work/nokogiri-1.20.0"
tar xf "$nokogiri/ports/archives/libxml2-2.13.9.tar.xz"
tar xf "$nokogiri/ports/archives/libxslt-1.1.43.tar.xz"
(
  export PATH="$(cat sdk-bin):$PATH" CC=clang AR=llvm-ar RANLIB=llvm-ranlib
  export CFLAGS="-O2 -D_WASI_EMULATED_SIGNAL" LIBS=-lwasi-emulated-signal
  export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig"
  cd "$work/libxml2-2.13.9"
  # WASI has no dup. Report ENOSYS on paths that need a duplicate descriptor.
  sed -i 's/= dup(.*);/= (errno = ENOSYS, -1);/' xmlIO.c
  ./configure --host=wasm32-wasi --prefix="$prefix" --disable-shared \
    --without-{python,threads,http,ftp,iconv,zlib,lzma,modules,readline,history}
  make -j"$(nproc)" libxml2.la
  make install-libLTLIBRARIES install-pkgconfigDATA install-binSCRIPTS
  make -C include install

  cd "$work/libxslt-1.1.43"
  ./configure --host=wasm32-wasi --prefix="$prefix" --disable-shared \
    --without-python --without-crypto --without-plugins --with-libxml-prefix="$prefix"
  make -C libxslt -j"$(nproc)" install
  make -C libexslt -j"$(nproc)" install

  mkdir "$work/gumbo"
  cd "$work/gumbo"
  clang $CFLAGS -c "$nokogiri"/gumbo-parser/src/*.c
  llvm-ar rcs "$prefix/lib/libgumbo.a" ./*.o
)

# Skip host probes and give ruby_wasm the static archives in link order.
cat > "$nokogiri/ext/nokogiri/extconf.rb" <<'RUBY'
require "mkmf"
ports = File.expand_path("../../../ports", __dir__)
gumbo = File.expand_path("../../gumbo-parser/src", __dir__)
$INCFLAGS << " -I#{ports}/include -I#{ports}/include/libxml2 -I#{gumbo}"
$defs.concat %w[-DHAVE_XMLCTXTSETOPTIONS -DHAVE_XMLSWITCHENCODINGNAME
                -DHAVE_XMLADDIDSAFE -DHAVE_RB_CATEGORY_WARNING]
create_makefile("nokogiri/nokogiri")
libs = %w[gumbo exslt xslt xml2].map { |name| "#{ports}/lib/lib#{name}.a" }
File.write("link.filelist", [File.expand_path("nokogiri.a"), *libs].join("\n"))
RUBY
bundle _4.1.4_ exec rbwasm build --ruby-version 4.1 --target wasm32-unknown-wasip1 \
  --build-profile full -o ruby.wasm
echo "Wasm: $work/ruby.wasm"
# Nokogiri's version information uses Gem::Version and Gem::Platform.
timeout -k 5 180 wasmtime --dir "$test_dir::/test" --dir "$root/scripts::/scripts" \
  --dir "$minitest/lib::/minitest" ruby.wasm --disable-gems -I/minitest \
  -rrubygems -r/bundle/setup.rb /scripts/guest.rb 4.1.0
