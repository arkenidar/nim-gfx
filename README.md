# nim-gfx

*Write once in Nim, render pixel-identically everywhere — desktop, Android, and the browser via WASM.*

> **Cross-browser pixel-fidelity, proven.** The whole renderer (SDL2 + Cairo + HarfBuzz + FreeType → WASM) is bit-identical in Chromium and Firefox — buffer hash `898BFE09`, canvas hash `99594A87`. The browser is just a framebuffer.

A small graphics facade for Nim: a window + renderer, colors, drawing
primitives, and input events — on top of raw SDL2/Cairo/HarfBuzz/FreeType FFI bindings (no
third-party bindings package).

This is the foundation layer for a Nim GUI / game stack: higher-level layers
(layout, views) import **only `gfx`** and never touch SDL.

## The vision → the result

**"Nim GUI everywhere"** — one Nim codebase, one all-C rendering stack,
WASM-first. It started as a plan and became working, shipped software.

The stack (all-C, no Pango / GLib / fontconfig):

```
Nim -> nim c -> C -> Emscripten -> WASM -> <canvas>
      SDL2 (shell/input) + Cairo (shapes) + HarfBuzz (shape) + FreeType (raster)
```

**1. Validated the HarfBuzz + FreeType text backend** (`2cfd522`)
- Headless test suite (`tests/` + `scripts/test.sh`).
- All 3 dependents build + run: `rememe-for-nim-gfx`, `rememe-duo-for-nim-client`,
  `ui-canvas-html-sdl`.
- Parity vs the browser canvas: **7.09% -> 4.12%** — the all-C text backend was a
  fidelity *win*.

**2. Built the WASM port, milestone by milestone**

| milestone | what | commit |
|---|---|---|
| A | toolchain `nim -> C -> Emscripten -> WASM` | `8bcc080` |
| B | SDL2 shell -> `<canvas>` | `f3d0fc0` |
| C | Cairo shapes | `30fc48b` |
| D | HarfBuzz + FreeType text | `fe39e62` |
| E | full `gfx` facade (`import gfx`) | `c2e2161` |

**3. Proved cross-vendor pixel-fidelity** (`3580808`)
- The same WASM, hash **`898BFE09`** identical in node (V8) · Chromium (V8) ·
  Firefox (SpiderMonkey).
- Reversed the "pixel-fidelity retired" conclusion: shipping *our own*
  deterministic renderer makes the browser a dumb framebuffer.

**4. WASM-ified a real usage, additively** (`rememe-for-nim-gfx` `e6eb92d`)
- Native build untouched; the game loop switched to `emscripten_set_main_loop`.

**5. Deployed + polished**
- Responsive canvas (mobile `100vh` fix) — `f5d74f8` / `90b9384`,
  `5091ad7` / `f5c10fc` / `4d14a87`.
- Font resolver (`setFontFile` + Termux paths) — `73e13ef`.
- Published live.

**6. Recorded it all** — time-capsule postscript (`ui-canvas-html-sdl` `d429782`).

### Live (maintainer's deployment)

- https://arkenidar.com/web/wasm/ — hub
- https://arkenidar.com/web/wasm/gfx/ — shapes + text demo
- https://arkenidar.com/web/wasm/rememe/ — the memory game

### Repo state (all clean, pushed)

| repo | state |
|---|---|
| `nim-gfx` | all-C facade, native **and** WASM working — `73e13ef` |
| `rememe-for-nim-gfx` | game, native + WASM + responsive — `4d14a87` |
| `rememe-duo-for-nim-client` | validated, untouched |
| `ui-canvas-html-sdl` | frozen time-capsule + postscript — `d429782` |
| `nim-gui` | seeded, **spec-only** |

### The one thing left

**`nim-gui` itself** — the actual toolkit (widgets / scene / layout, WASM-first).
`nim-gfx` is now the proven foundation; the toolkit is the natural next build.

## Roadmap

**`nim-gfx` = gfx + minimal_ui + minimal_net** — graphics, a minimal UI kit for
redefineable widgeting, and minimal reusable net-enabling utils. Dependencies
are one-way: `gfx.*` never knows about `ui.*`.

```
src/
  gfx...             # graphics + input (draw, pollEvent, clip, ...)
  ui/
    events.nim        # shape hit-testing (hitRect / hitCircle / hitRoundedRect)
    layout.nim        # FOX-inspired layout engine (hints + packer + matrix)
    grapheme.nim      # UAX #29 extended grapheme clusters (generated tables)
    textmodel.nim     # pure text editing: buffer + cursor + selection
    widgets.nim       # reusable widgets (Button / TextField / Label / ScrollPane)
  net/                # minimal net-enabling utils (http + jsonmin) — planned
```

| Area | Status |
|---|---|
| Single backend (SDL2 + Cairo + HarfBuzz + FreeType), no flags | done |
| Input: key / mouse / text / wheel / touch(finger) / resize + clip rect | done |
| Text: `drawText` / `drawTextWrapped` / `textSize` (HarfBuzz + FreeType) | done |
| Fixed logical canvas + letterbox (rememe's model; draw + input consistent) | done |
| Window controls: `maximize` / `setFullscreen` / `windowSize` | done |
| `ui/events`: shape hit-testing | done |
| `ui/layout`: FOX-inspired layout engine (hints + packer + matrix) | done |
| `ui/grapheme`: UAX #29 grapheme clusters (Unicode 16.0.0, 1093/1093 tests) | done |
| `ui/textmodel`: pure editing model (grapheme-aware) | done |
| `ui/widgets`: reusable widget layer | next |
| `net/`: minimal HTTP + JSON | planned |
| Clipboard (copy/paste) | next |

### Text input (unified, customizable)

One editing model + one widget + property flags — input *kinds* are flags, not
widget classes. **`TextField.linesCount = 1` is a text-input; `linesCount > 1`
is a text-area.** Flags cover `maxLen` / `uppercase` / `masked` / `numeric` /
`validate`. Multi-line is deferred: `linesCount` is in the API from the start,
but `moveUp`/`moveDown` and wrap/scroll rendering land when a real consumer
needs them.

## Backend

One backend, no compile-time flags: **SDL2** (window + input) + **Cairo**
(drawing) + **HarfBuzz** (shape) + **FreeType** (raster).

Coordinates are logical after `setLogicalSize` — a fixed canvas, letterboxed
into the window (rememe's model: one canvas, one mapping, no modes). Without it
they are window pixels.

For a responsive layout, re-call `setLogicalSize` from the `evResize` handler
with a canvas matching the new window orientation (e.g. portrait 480x640 vs
landscape 640x480) and re-layout your content — see the examples.

Text is shaped with **HarfBuzz** and rasterized with **Cairo** (via **FreeType**).
Fonts are loaded *by file* — no fontconfig, no GLib — so the stack is all-C and
WASM-ready. The default font is DejaVu Sans
(`/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf`); the `family` argument is
currently ignored (point `DEFAULT_FONT` in `gfx_cairo_sdl2.nim` elsewhere).

## API

```nim
# types
type Color            # {r, g, b, a: uint8}
type Window; Renderer # opaque
type Key              # keyNone, keyBackspace, keyTab, keyEnter, keyEscape,
                      # keySpace, keyDelete, keyLeft/Right/Up/Down, keyHome/keyEnd,
                      # keyA..keyZ, key0..key9
type Button           # btnNone, btnLeft, btnMiddle, btnRight
type EventKind        # evNone, evQuit, evKeyDown/Up, evMouseDown/Up/Motion/Wheel,
                      # evTextInput, evFingerDown/Up/Motion, evResize
type Event            # { kind, key, button, mouseX/Y, wheelX/Y, text,
                      #   fingerId, fingerX/Y/Dx/Dy/pressure, resizeW/H }

# colors
proc rgb(r, g, b: uint8, a: uint8 = 255): Color
proc black/white/gray(a: uint8 = 255): Color

# lifecycle
proc openWindow(title: string, w, h: int): (Window, Renderer)
proc close(w: Window, r: Renderer)
proc shutdown()

# window controls
proc windowSize(w: Window): (int, int)
proc maximize(w: Window)
proc setFullscreen(w: Window, fs: bool)

# logical canvas (fixed, letterboxed into the window)
proc setLogicalSize(r: Renderer, w, h: float)

# drawing
proc clear, fillRect, drawLine, drawCircle, drawCircleOutline, roundedRect
proc setClipRect(r: Renderer, x, y, w, h: float)
proc resetClip(r: Renderer)
proc present(r: Renderer)

# text (HarfBuzz + FreeType)
proc drawText(r, x, y, text, c, size = 12.0, family = "sans")
proc drawTextWrapped(r, x, y, width, text, c, size, family)
proc textSize(r, text, size, family): (int, int)

# time + input
proc ticks(): int
proc pollEvent(): Option[Event]
```

## Build & run

```sh
# requires SDL2 + libcairo + harfbuzz + freetype; Nim >= 2.0
nim c -r examples/hello.nim
```

A window opens, draws a few primitives, and closes on `Esc` or the window ✕.

## Build all examples (scripts)

```sh
./scripts/build-all.sh       # every examples/*.nim -> bin/
./scripts/build-all-win.sh   # every examples/*.nim -> bin/*.exe (cross-compile)
```

`build-all.sh` builds every `.nim` in `examples/` automatically.
`build-all-win.sh` cross-compiles from Linux (needs `gcc-mingw-w64-x86-64` and
the MSYS2 import libs; override `MSYS2_MINGW_LIB` if your MSYS2 is elsewhere)
and, if `wine` is installed, smoke-tests each `.exe --smoke` (one frame, exit).
The Wine step also seeds one host font into Wine's prefix
(`~/.wine/drive_c/windows/Fonts`, which Wine ships empty) so the FreeType text
backend has a font to find; on real Windows this isn't needed.

On Termux: `./scripts/termux-setup.sh`, then `./scripts/build-all.sh`.

## Tests

```sh
./scripts/test.sh   # headless: build + smoke-run examples + text-render pixel check
```

Runs headless (`SDL_VIDEODRIVER=dummy`): builds + smoke-runs `hello` and
`textdemo` (`--smoke`), then renders text + shapes to a PNG and asserts that real
glyphs rasterized (`tests/text_render.nim` + a Pillow pixel check).

## Windows (MSYS2 MinGW64)

On Windows, the easiest native build is via MSYS2's **MinGW64** environment.
Use the **`MSYS2 MinGW64`** shell — *not* the plain `MSYS2` shell, whose binaries
depend on `msys-2.0.dll`:

```sh
# in the MSYS2 MinGW64 shell
pacman -S mingw-w64-x86_64-SDL2           # SDL2
pacman -S mingw-w64-x86_64-cairo          # Cairo
pacman -S mingw-w64-x86_64-harfbuzz       # HarfBuzz (text shaping)
pacman -S mingw-w64-x86_64-freetype      # FreeType (glyph raster)

nim c -r examples/hello.nim
```

Inside the MinGW64 shell, `-lcairo` and `-lSDL2` resolve from `/mingw64/lib`
automatically, and running the built `.exe` from that same shell finds the
Cairo DLLs because `/mingw64/bin` is already on `PATH`.

For local dev you can skip copying DLLs and just keep the MinGW64 `bin` on
`PATH` (it is, inside the shell); add `C:\msys64\mingw64\bin` to the system
`PATH` to double-click from Explorer. Under Wine, use
`WINEPATH=/path/to/msys64/mingw64/bin`. To ship a *standalone* `.exe`, copy the
DLLs beside it:

```sh
ldd examples/hello.exe
# typical: libcairo-2.dll, libpixman-1-0.dll, libpng16-16.dll, zlib1.dll,
#          libharfbuzz-0.dll, libfreetype-6.dll, ...
```

### Cross-compiling from Linux (to test under Wine)

With `gcc-mingw-w64-x86-64` installed you can build Windows `.exe` files and run
them under Wine. Put the needed *import* libs in a neutral `-L` dir so they
don't clash with the host mingw runtime (add HarfBuzz/FreeType's for `textdemo`):

```sh
mkdir -p /tmp/winlib && cp <msys64>/mingw64/lib/libSDL2.dll.a <msys64>/mingw64/lib/libcairo.dll.a /tmp/winlib/
nim c --os:windows --cpu:amd64 --cc:gcc \
     --gcc.exe:x86_64-w64-mingw32-gcc --gcc.linkerexe:x86_64-w64-mingw32-gcc \
     --passL:-L/tmp/winlib -o:hello.exe examples/hello.nim
WINEPATH=<msys64>/mingw64/bin wine hello.exe --smoke
```

## Termux (Android)

`nim`, `sdl2` and `libcairo` are packaged (run under Termux:X11 with
`DISPLAY=:0`):

```sh
./scripts/termux-setup.sh        # nim, sdl2, libcairo, harfbuzz, freetype, ttf-dejavu, openbox
git clone https://github.com/arkenidar/nim-gfx && cd nim-gfx
nim c -r examples/textdemo.nim
```

On Termux the window fills the screen either way: without a WM it auto-sizes
to the display and centers itself, and with a WM (e.g. `openbox`) it stays
maximized — re-maximizing on screen rotation. The fixed logical canvas
re-letterboxes itself.

For the fullscreen toggle (`F`) and WM-managed rotation, install a lightweight
window manager (`pkg install openbox`) and start it before your app —
`DISPLAY=:0 openbox &` (or set it as Termux:X11's startup command). Without a
WM, fullscreen (`SDL_WINDOW_FULLSCREEN_DESKTOP`) has no effect.

## Layout

```
src/
  gfx.nim            # public facade (single backend)
  gfx_cairo_sdl2.nim # Cairo software backend on the SDL2 shell
  sdl2.nim           # raw SDL2 FFI + window/input helpers
  sdl2_events.nim    # SDL2 -> gfx event translation
  cairo.nim          # raw Cairo FFI subset
  harfbuzz.nim       # raw HarfBuzz FFI subset (text shaping)
  freetype.nim       # raw FreeType FFI subset (glyph raster)
  ui/
    events.nim       # shape hit-testing (hitRect / hitCircle / hitRoundedRect)
    layout.nim       # FOX-inspired layout engine (hints + packer + matrix)
examples/
  hello.nim          # smoke test
  textdemo.nim       # text + picking demo
  layoutdemo.nim     # responsive layout (no letterbox)
tests/
  text_render.nim    # pixel regression (HarfBuzz + FreeType)
  layout_test.nim    # pure geometry asserts for ui/layout
```

## License

[MIT](LICENSE). See [NOTICE.md](NOTICE.md) for third-party library licenses.
