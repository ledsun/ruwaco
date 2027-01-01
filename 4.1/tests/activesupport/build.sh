#!/usr/bin/env bash
set -euo pipefail

test_dir=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$test_dir/../../.." && pwd)
minitest=$(cd "$root" && bundle info --path minitest)
mkdir -p "$root/.work"
work=$(mktemp -d "${TMPDIR:-$root/.work}/activesupport-wasi.XXXXXXXX")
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
gem "bigdecimal", "= 4.1.4"
gem "activesupport", "= 8.1.4.1"
# WASI has no system zoneinfo database for Time.find_zone!.
gem "tzinfo-data", "= 1.2026.6"
gem "ruby_wasm", "= 2.11.1"
gem "logger", "= 1.7.0"
GEMS
bundle _4.1.4_ install
# JSON feature checks miss functions declared in xmalloc.h, hash.h and string.h.
CONFIGURE_ARGS="--with-cppflags=-DHAVE_RUBY_XFREE_SIZED\ -DHAVE_RB_HASH_BULK_INSERT\ -DHAVE_RB_STR_TO_INTERNED_STR\ -DHAVE_RB_ENC_INTERNED_STR" \
bundle _4.1.4_ exec rbwasm build --ruby-version 4.1 --target wasm32-unknown-wasip1 \
  --build-profile full -o ruby.wasm
echo "Wasm: $work/ruby.wasm"
status=0
for test in "$test_dir"/*/test.rb; do
  relative=${test#"$test_dir"/}
  echo "== static wasmtime $relative"
  timeout -k 5 180 wasmtime --dir "$test_dir::/test" --dir "$root/scripts::/scripts" \
    --dir "$minitest/lib::/minitest" ruby.wasm --disable-gems -I/minitest \
    -r/bundle/setup.rb /scripts/guest.rb 4.1.0 "$relative" || status=1
done
exit "$status"
