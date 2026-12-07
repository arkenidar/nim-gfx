# wasm/gfx_scene.nim — the full gfx facade (SDL2 + Cairo + HarfBuzz/FreeType) in WASM.
import gfx

when defined(emscripten):
  {.passL: "--embed-file=wasm/DejaVuSans.ttf".}  # text font (embedded at /wasm/DejaVuSans.ttf)
  type EmCallbackFunc = proc() {.cdecl.}
  proc emscripten_set_main_loop(callback: EmCallbackFunc; fps: cint; simulateInfiniteLoop: cint) {.importc, cdecl.}

var gRen: Renderer

proc render() {.cdecl.} =
  discard pollEvent()
  clear(gRen, gray(24))
  fillRect(gRen, 40, 40, 120, 80, rgb(90, 140, 255))
  drawCircle(gRen, 320, 240, 120, rgb(255, 200, 60))
  drawCircleOutline(gRen, 320, 240, 120, rgb(255, 255, 255))
  drawLine(gRen, 40, 400, 600, 400, rgb(120, 220, 120))
  roundedRect(gRen, 420, 320, 160, 90, 20, rgb(200, 120, 255))
  drawText(gRen, 190, 90, "Hello WASM gfx", rgb(255, 255, 255), 28)
  drawTextWrapped(gRen, 40, 420, 560,
    "the quick brown fox jumps over the lazy dog", rgb(200, 200, 200), 16)
  present(gRen)

proc main() =
  let (win, ren) = openWindow("gfx scene", 640, 480)
  gRen = ren
  setLogicalSize(ren, 640, 480)  # letterbox the 640x480 scene into the viewport
  when defined(emscripten):
    emscripten_set_main_loop(render, 0, 1)  # browser rAF loop; re-renders on resize
  else:
    render()  # one-shot for headless checks

main()
