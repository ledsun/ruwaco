#!/usr/bin/env bash
set -euo pipefail

test_dir=$(cd "$(dirname "$0")" && pwd)
gem_dir=$(cd "$(dirname "$(realpath "$0")")" && pwd)
root=$(cd "$gem_dir/../../.." && pwd)
minitest=$(cd "$root" && bundle info --path minitest)
mkdir -p "$root/.work"
work=$(mktemp -d "${TMPDIR:-$root/.work}/liquid-wasi.XXXXXXXX")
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
gem "liquid", "= 5.14.1"
gem "base64", "= 0.3.0"
gem "ruby_wasm", "= 2.11.3"
gem "logger", "= 1.7.0"
GEMS
bundle _4.1.4_ install
# Cross-compilation misses rb_reg_onig_match, declared in Ruby 4.1 ruby/re.h.
CONFIGURE_ARGS="--with-cppflags=-DHAVE_RB_REG_ONIG_MATCH" \
bundle _4.1.4_ exec rbwasm build --ruby-version 4.1 --target wasm32-unknown-wasip1 \
  --build-profile full -o ruby.wasm
echo "Wasm: $work/ruby.wasm"
timeout -k 5 180 wasmtime --dir "$test_dir::/test" --dir "$root/scripts::/scripts" \
  --dir "$minitest/lib::/minitest" ruby.wasm --disable-gems -I/minitest \
  -r/bundle/setup.rb /scripts/guest.rb 4.1.0
