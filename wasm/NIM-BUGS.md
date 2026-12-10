# Nim 2.4.x WASM-target bugs & gotchas

Consolidated record of the Nim compiler/backend issues hit while targeting
`wasm32-emscripten` (build recipe: `--os:standalone --cpu:wasm32 -d:emscripten
--threads:off`). The workarounds live in the codebase; this file is the single
place that explains *why* they exist.

## Compiler / backend crashes

### 1. `std/json.parseJson` crashes the compiler (wasm32)

Under `--os:standalone --cpu:wasm32 -d:emscripten`, `std/json`'s `parseJson`
crashes the Nim 2.4.x compiler.

- **Workaround:** `rememe-duo-for-nim-client/src/jsonmin.nim` — a minimal
  recursive-descent parser that reuses `std/json`'s `JsonNode` constructors but
  never calls `parseJson`.

### 2. `try/except` around a `ref` value crashes the wasm32 backend

The same target also crashes on `try/except` guarding a `ref` value.

- **Workaround:** the JSON parser is **exception-free** — it reports failure via
  a `nil` result instead of `raise`. Avoid `try/except` around `ref` on this
  backend generally.

## Build-target constraints

### 3. `--threads:on` → undefined `emulatedThreadVars` const

With threads on, `lib/system/arc.nim` references an undefined
`emulatedThreadVars` const on this path (Nim 2.4.2).

- **Workaround:** every WASM build passes `--threads:off`.

### 4. `--os:emscripten` removed in Nim 2.x

Nim 2.x removed the `--os:emscripten` target.

- **Workaround:** use `--os:standalone --cpu:wasm32 -d:emscripten`. `--os:standalone`
  also requires a `panicoverride.nim` in the project dir (defines `panic` /
  `rawoutput`).

## FFI / language gotchas

### 5. `{.importc.}` conflicts with `<emscripten.h>` declarations

Declaring `emscripten_set_main_loop` via `{.importc.}` conflicts with the
header's declaration (`bool simulate_infinite_loop` vs a `cint` binding) →
"conflicting types" error.

- **Workaround:** declare it `{.importc, header: "emscripten.h".}` so Nim uses the
  header's own declaration instead of emitting a conflicting one.

### 6. Case-insensitive module/const collision

`const wasmDeps` collided with the module name `wasmdeps` (Nim identifiers are
case-insensitive), so `wasmDeps` resolved to `void`.

- **Workaround:** name the const distinctly from its module — `wasmDepsPrefix` in
  `src/wasmdeps.nim`.
