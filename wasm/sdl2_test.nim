# wasm/sdl2_test.nim — Milestone B: SDL2 shell in WASM (Emscripten SDL2 port).
type
  SDL_Window = object
  SDL_Renderer = object

const
  SDL_INIT_VIDEO = 0x0000_0020'u32
  SDL_WINDOW_SHOWN = 0x0000_0004'u32
  SDL_RENDERER_SOFTWARE = 0x0000_0001'u32

proc SDL_Init(flags: uint32): cint {.importc: "SDL_Init", cdecl.}
proc SDL_CreateWindow(title: cstring; x, y, w, h: cint; flags: uint32): ptr SDL_Window {.importc: "SDL_CreateWindow", cdecl.}
proc SDL_CreateRenderer(window: ptr SDL_Window; index: cint; flags: uint32): ptr SDL_Renderer {.importc: "SDL_CreateRenderer", cdecl.}
proc SDL_SetRenderDrawColor(renderer: ptr SDL_Renderer; r, g, b, a: uint8): cint {.importc: "SDL_SetRenderDrawColor", cdecl.}
proc SDL_RenderClear(renderer: ptr SDL_Renderer): cint {.importc: "SDL_RenderClear", cdecl.}
proc SDL_RenderPresent(renderer: ptr SDL_Renderer) {.importc: "SDL_RenderPresent", cdecl.}

{.passC: "-sUSE_SDL=2".}
{.passL: "-sUSE_SDL=2".}

proc main() =
  if SDL_Init(SDL_INIT_VIDEO) != 0:
    echo "SDL_Init failed"
    return
  let win = SDL_CreateWindow("sdl wasm", 100, 100, 320, 240, SDL_WINDOW_SHOWN)
  let ren = SDL_CreateRenderer(win, -1, SDL_RENDERER_SOFTWARE)
  if ren.isNil:
    echo "CreateRenderer failed"
    return
  discard SDL_SetRenderDrawColor(ren, 40, 60, 120, 255)
  discard SDL_RenderClear(ren)
  SDL_RenderPresent(ren)
  echo "SDL2 frame rendered"
  # Do NOT quit: keep the frame on the canvas for the browser screenshot.

main()
