# wasm/gfx_scene.nim — the full gfx facade (SDL2 + Cairo + HarfBuzz/FreeType) in WASM.
import gfx

when defined(emscripten):
  {.passL: "--embed-file=wasm/DejaVuSans.ttf".}  # text font (embedded at /wasm/DejaVuSans.ttf)

proc main() =
  let (win, ren) = openWindow("gfx scene", 640, 480)
  clear(ren, gray(24))
  fillRect(ren, 40, 40, 120, 80, rgb(90, 140, 255))
  drawCircle(ren, 320, 240, 120, rgb(255, 200, 60))
  drawCircleOutline(ren, 320, 240, 120, rgb(255, 255, 255))
  drawLine(ren, 40, 400, 600, 400, rgb(120, 220, 120))
  roundedRect(ren, 420, 320, 160, 90, 20, rgb(200, 120, 255))
  drawText(ren, 190, 90, "Hello WASM gfx", rgb(255, 255, 255), 28)
  drawTextWrapped(ren, 40, 420, 560,
    "the quick brown fox jumps over the lazy dog", rgb(200, 200, 200), 16)
  present(ren)
  # don't quit — keep the frame on the canvas for the browser screenshot

main()
