# tests/text_render.nim — headless regression test for the text path.
#
# Renders shapes + text into a PNG and asserts sane text metrics. The pixel-level
# check (that glyphs really rasterized) lives in scripts/test.sh, which decodes
# the PNG with Pillow. Run via:  ./scripts/test.sh
#
# Or directly:  SDL_VIDEODRIVER=dummy nim c -r tests/text_render.nim -- out.png

import std/os
import gfx

proc main() =
  let outPng = if paramCount() >= 1: paramStr(1) else: "text_render.png"
  let (win, ren) = openWindow("text_render", 320, 140)
  clear(ren, gray(255))

  # Shapes (path unaffected by the text-backend change — sanity only).
  fillRect(ren, 10, 10, 40, 30, rgb(200, 0, 0))
  drawCircle(ren, 70, 25, 12, rgb(0, 120, 0))

  # Text — the HarfBuzz + FreeType path under test.
  drawText(ren, 10, 50, "Hello World 123", rgb(0, 0, 0), 16, "sans")
  drawTextWrapped(ren, 10, 80, 300,
    "the quick brown fox jumps over the lazy dog", rgb(0, 0, 0), 12, "sans")

  let (tw, th) = textSize(ren, "Hello", 16, "sans")
  echo "textSize(Hello, 16) = (", tw, ", ", th, ")"
  doAssert tw > 10 and tw < 200, "implausible text width: " & $tw
  doAssert th > 5 and th < 100, "implausible text height: " & $th

  savePng(ren, outPng)
  close(win, ren)
  shutdown()
  echo "wrote ", outPng

main()
