#!/usr/bin/env sh
# Build + run the WASM smoke test. Requires emcc (Emscripten) and node.
#
# Nim 2.x removed `--os:emscripten`; the working recipe is:
#   --os:standalone --cpu:wasm32 -d:emscripten --threads:off
set -e
cd "$(dirname "$0")"
nim c --os:standalone --cpu:wasm32 -d:emscripten --threads:off -o:hello.js hello.nim
echo "built hello.js + hello.wasm"
node hello.js
