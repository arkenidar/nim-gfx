# wasmdeps.nim — the WASM cross-compiled deps prefix (cairo/pixman/freetype/harfbuzz).
#
# The WASM backend links static libraries that are built once (see
# wasm/deps-build.md) and installed into $HOME/wasm-deps/prefix. Resolve that
# prefix at compile time so the WASM build works on any machine, not just the
# maintainer's:
#   - default:  $HOME/wasm-deps/prefix   (matches deps-build.md's --prefix)
#   - override: WASM_DEPS=/custom/prefix
import std/os

const wasmDepsPrefix* = static:
  getEnv("WASM_DEPS", getEnv("HOME") & "/wasm-deps/prefix")
