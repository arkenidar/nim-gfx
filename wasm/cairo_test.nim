# wasm/cairo_test.nim — Milestone C: Cairo shapes in WASM (image surface, node).
type
  cairo_surface_t = object
  cairo_t = object

const CAIRO_FORMAT_ARGB32 = 0

proc cairo_image_surface_create(format: cint; width, height: cint): ptr cairo_surface_t {.importc, cdecl.}
proc cairo_create(target: ptr cairo_surface_t): ptr cairo_t {.importc, cdecl.}
proc cairo_set_source_rgba(cr: ptr cairo_t; r, g, b, a: cdouble) {.importc, cdecl.}
proc cairo_paint(cr: ptr cairo_t) {.importc, cdecl.}
proc cairo_rectangle(cr: ptr cairo_t; x, y, w, h: cdouble) {.importc, cdecl.}
proc cairo_fill(cr: ptr cairo_t) {.importc, cdecl.}
proc cairo_arc(cr: ptr cairo_t; cx, cy, radius, a1, a2: cdouble) {.importc, cdecl.}
proc cairo_image_surface_get_data(surface: ptr cairo_surface_t): ptr UncheckedArray[uint32] {.importc, cdecl.}
proc cairo_destroy(cr: ptr cairo_t) {.importc, cdecl.}
proc cairo_surface_destroy(surface: ptr cairo_surface_t) {.importc, cdecl.}

const D = "/home/arkenidar/wasm-deps/cairo-1.18.6/build"
{.passL: D & "/src/libcairo.a " & D & "/subprojects/pixman-0.44.2/pixman/libpixman-1.a -lm".}

proc main() =
  let surf = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, 320, 240)
  let cr = cairo_create(surf)
  cairo_set_source_rgba(cr, 1, 1, 1, 1)
  cairo_paint(cr)
  cairo_set_source_rgba(cr, 40.0/255.0, 60.0/255.0, 120.0/255.0, 1)
  cairo_rectangle(cr, 20, 20, 100, 80)
  cairo_fill(cr)
  cairo_set_source_rgba(cr, 1, 0, 0, 1)
  cairo_arc(cr, 200, 120, 50, 0, 6.2832)
  cairo_fill(cr)
  let data = cairo_image_surface_get_data(surf)
  let bluePx = data[40 * 320 + 60]
  let redPx = data[120 * 320 + 200]
  let whitePx = data[10 * 320 + 10]
  echo "blue=", bluePx, " red=", redPx, " white=", whitePx
  let blueOK = (bluePx and 0xff) == 120 and ((bluePx shr 8) and 0xff) == 60 and ((bluePx shr 16) and 0xff) == 40
  let redOK = (redPx and 0xff) == 0 and ((redPx shr 16) and 0xff) == 255
  if blueOK and redOK:
    echo "cairo shapes OK"
  else:
    echo "cairo shapes MISMATCH"
  cairo_destroy(cr)
  cairo_surface_destroy(surf)

main()
