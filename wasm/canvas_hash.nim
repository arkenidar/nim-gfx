# wasm/canvas_hash.nim — canvas-level pixel-fidelity: render to the SDL2 <canvas>
# and hash the *canvas* pixels (read back via getImageData in the page JS).
import gfx

when defined(emscripten):
  {.passL: "--embed-file=wasm/DejaVuSans.ttf".}

proc main() =
  let (win, ren) = openWindow("canvas hash", 640, 480)
  clear(ren, gray(24))
  fillRect(ren, 40, 40, 120, 80, rgb(90, 140, 255))
  drawCircle(ren, 320, 240, 120, rgb(255, 200, 60))
  drawCircleOutline(ren, 320, 240, 120, rgb(255, 255, 255))
  drawLine(ren, 40, 400, 600, 400, rgb(120, 220, 120))
  drawText(ren, 200, 90, "Hello WASM", rgb(255, 255, 255), 28)
  present(ren)
  # one-shot: the frame stays on the canvas

main()
