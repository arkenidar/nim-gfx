# WASM target (nim-gfx, lower-level-first)

Status: **Milestone A done** — the `nim -> C -> Emscripten -> WASM` pipeline works
end-to-end (`node hello.js` prints `hello from wasm via nim`).

Next (in order): SDL2 shell in WASM (`-s USE_SDL=2`) -> Cairo (shapes) ->
HarfBuzz + FreeType (text) -> the full `gfx` facade in WASM.

## Recipe (Nim 2.x)

Nim 2.x removed the old `--os:emscripten` target. The working invocation is:

```sh
nim c --os:standalone --cpu:wasm32 -d:emscripten --threads:off -o:hello.js hello.nim
```

- `--os:standalone` requires a `panicoverride.nim` in the project dir (defines
  `proc panic(msg)` and `proc rawoutput(msg)`).
- `--threads:off` is required: with threads on, `lib/system/arc.nim` references an
  undefined `emulatedThreadVars` const on this path (Nim 2.4.2).
- `-d:emscripten` activates the `emcc` toolchain (see `config/nim.cfg`
  `@if emscripten:` — it maps `cc=clang`, `clang.exe=emcc`).

## Run

```sh
./build.sh        # builds + runs under node
node hello.js     # prints "hello from wasm via nim"
```
