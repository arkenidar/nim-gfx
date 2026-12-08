# WASM target (nim-gfx, lower-level-first)

Status:
- **Milestone A done** — `nim -> C -> Emscripten -> WASM` pipeline works (`node`).
- **Milestone B done** — SDL2 shell in WASM renders to `<canvas>` (76800 px).
- **Milestone C done** — Cairo (shapes) in WASM: image surface renders a rect +
  circle pixel-correct (`node cairo_test.js` -> "cairo shapes OK"). Built pixman +
  Cairo from source (see `deps-build.md`).

- **Milestone D done** — text in WASM: HarfBuzz shapes + Cairo/FreeType rasterizes
  (`node text_test.js` -> "text rendering OK"). Built freetype + harfbuzz + cairo-ft
  (see `deps-build.md`).

- **Milestone E done** — the full `gfx` facade (`import gfx`) compiles to WASM
  and renders shapes + text to `<canvas>` (`wasm/gfx_scene.nim`; headless Chromium
  screenshot shows the blue rect / orange circle / green line / purple rounded-rect
  / white title text / wrapped paragraph).

## Cross-vendor pixel-fidelity (confirmed)

The whole renderer (SDL2 + Cairo/pixman + HarfBuzz + FreeType) is deterministic,
so the WASM port produces **bit-identical pixels across browsers/vendors**.
`hash_test.nim` renders shapes + text to an in-memory surface and prints an
FNV-1a hash of the full RGBA buffer:

| engine | hash |
|---|---|
| node (V8) | `898BFE09` |
| Chromium (V8) | `898BFE09` |
| Firefox (SpiderMonkey) | `898BFE09` |

`canvas_hash.nim` renders to the actual SDL2 `<canvas>` and the page hashes the
canvas pixels via `getImageData` (closing the buffer → canvas gap):

| engine | canvas hash |
|---|---|
| Chromium (V8) | `99594A87` |
| Firefox (SpiderMonkey) | `99594A87` |

This reverses the "pixel-fidelity retired" conclusion from the time-capsule:
fidelity is impossible when *matching the browser's own canvas*, but achievable
when *shipping our own deterministic renderer as WASM*.

Next: WASM-ify a real usage (e.g. rememe-for-nim-gfx).

## Recipe (Nim 2.x)

Nim 2.x removed `--os:emscripten`; the working invocation is:

    nim c --os:standalone --cpu:wasm32 -d:emscripten --threads:off -o:foo.js foo.nim

- `--os:standalone` requires `panicoverride.nim` in the project dir (defines
  `proc panic` / `proc rawoutput`).
- `--threads:off` is required: with threads on, `lib/system/arc.nim` references an
  undefined `emulatedThreadVars` const on this path (Nim 2.4.2).
- `-d:emscripten` activates the `emcc` toolchain (`config/nim.cfg` `@if emscripten`).

SDL2 comes from Emscripten's port, not `-lSDL2`:

    {.passC: "-sUSE_SDL=2".}
    {.passL: "-sUSE_SDL=2".}

Use `SDL_RENDERER_SOFTWARE` (0x1) for headless / 2D-canvas rendering (no WebGL).

## One-time Emscripten setup (Debian/Ubuntu package)

The distro `emscripten` package ships with `FROZEN_CACHE = True` and a root-owned
cache, which blocks port fetching (SDL2). Fix once:

    sudo chmod -R a+rwX /usr/share/emscripten/cache
    sudo sed -i 's/FROZEN_CACHE = True/FROZEN_CACHE = False/' /usr/share/emscripten/.emscripten

## Run in the browser

The `.wasm` must be served over HTTP (not `file://`):

    cd wasm
    python3 -m http.server 8137   # then open http://localhost:8137/sdl2_test.html

Headless screenshot check:

    python3 -m http.server 8137 & sleep 1
    chromium --headless --hide-scrollbars --virtual-time-budget=6000 \
      --run-all-compositor-stages-before-draw \
      --screenshot=/tmp/shot.png http://localhost:8137/sdl2_test.html
