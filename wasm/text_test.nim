# wasm/text_test.nim — Milestone D: HarfBuzz shape + Cairo/FreeType raster in WASM.
import wasmdeps

type
  cairo_surface_t = object
  cairo_t = object
  cairo_font_face_t = object
  hb_blob_t = object
  hb_face_t = object
  hb_font_t = object
  hb_buffer_t = object
  cairo_glyph_t {.bycopy.} = object
    index: culong
    x, y: cdouble
  hb_glyph_info_t {.bycopy.} = object
    codepoint, mask, cluster, var1, var2: uint32
  hb_glyph_position_t {.bycopy.} = object
    xAdvance, yAdvance, xOffset, yOffset: int32
    varr: uint32

# FreeType
proc FT_Init_FreeType(library: ptr pointer): cint {.importc, cdecl.}
proc FT_New_Face(library: pointer; path: cstring; index: clong; face: ptr pointer): cint {.importc, cdecl.}
# HarfBuzz
proc hb_blob_create_from_file(path: cstring): ptr hb_blob_t {.importc, cdecl.}
proc hb_face_create(blob: ptr hb_blob_t; index: cuint): ptr hb_face_t {.importc, cdecl.}
proc hb_font_create(face: ptr hb_face_t): ptr hb_font_t {.importc, cdecl.}
proc hb_ot_font_set_funcs(font: ptr hb_font_t) {.importc, cdecl.}
proc hb_font_set_scale(font: ptr hb_font_t; xs, ys: cint) {.importc, cdecl.}
proc hb_buffer_create(): ptr hb_buffer_t {.importc, cdecl.}
proc hb_buffer_add_utf8(buf: ptr hb_buffer_t; text: cstring; textLen: cint; itemOffset: cuint; itemLen: cint) {.importc, cdecl.}
proc hb_buffer_guess_segment_properties(buf: ptr hb_buffer_t) {.importc, cdecl.}
proc hb_shape(font: ptr hb_font_t; buf: ptr hb_buffer_t; features: pointer; num: cuint) {.importc, cdecl.}
proc hb_buffer_get_glyph_infos(buf: ptr hb_buffer_t; length: ptr cuint): ptr UncheckedArray[hb_glyph_info_t] {.importc, cdecl.}
proc hb_buffer_get_glyph_positions(buf: ptr hb_buffer_t; length: ptr cuint): ptr UncheckedArray[hb_glyph_position_t] {.importc, cdecl.}
proc hb_buffer_destroy(buf: ptr hb_buffer_t) {.importc, cdecl.}
# Cairo
proc cairo_image_surface_create(format: cint; w, h: cint): ptr cairo_surface_t {.importc, cdecl.}
proc cairo_create(target: ptr cairo_surface_t): ptr cairo_t {.importc, cdecl.}
proc cairo_set_source_rgba(cr: ptr cairo_t; r, g, b, a: cdouble) {.importc, cdecl.}
proc cairo_paint(cr: ptr cairo_t) {.importc, cdecl.}
proc cairo_ft_font_face_create_for_ft_face(face: pointer; loadFlags: cint): ptr cairo_font_face_t {.importc, cdecl.}
proc cairo_set_font_face(cr: ptr cairo_t; face: ptr cairo_font_face_t) {.importc, cdecl.}
proc cairo_set_font_size(cr: ptr cairo_t; size: cdouble) {.importc, cdecl.}
proc cairo_show_glyphs(cr: ptr cairo_t; glyphs: ptr cairo_glyph_t; num: cint) {.importc, cdecl.}
proc cairo_image_surface_get_data(surface: ptr cairo_surface_t): ptr UncheckedArray[uint32] {.importc, cdecl.}

{.passL: wasmDepsPrefix & "/lib/libcairo.a " & wasmDepsPrefix & "/lib/libpixman-1.a " & wasmDepsPrefix & "/lib/libfreetype.a " & wasmDepsPrefix & "/lib/libharfbuzz.a -lm -lc++".}
{.passL: "--embed-file=wasm/DejaVuSans.ttf".}

const FONT = "/wasm/DejaVuSans.ttf"

proc main() =
  var lib: pointer
  var ftFace: pointer
  if FT_Init_FreeType(addr lib) != 0:
    echo "FT_Init_FreeType failed"; return
  if FT_New_Face(lib, FONT, 0, addr ftFace) != 0:
    echo "FT_New_Face failed"; return
  let blob = hb_blob_create_from_file(FONT)
  if blob.isNil:
    echo "hb_blob failed"; return
  let hbFace = hb_face_create(blob, 0)
  let hbFont = hb_font_create(hbFace)
  hb_ot_font_set_funcs(hbFont)
  let surf = cairo_image_surface_create(0, 200, 60)
  let cr = cairo_create(surf)
  cairo_set_source_rgba(cr, 1, 1, 1, 1)
  cairo_paint(cr)
  let cairoFace = cairo_ft_font_face_create_for_ft_face(ftFace, 0)
  cairo_set_font_face(cr, cairoFace)
  cairo_set_font_size(cr, 32)
  hb_font_set_scale(hbFont, cint(32.0 * 1024.0), cint(32.0 * 1024.0))
  let buf = hb_buffer_create()
  hb_buffer_add_utf8(buf, "Hi", -1, 0, -1)
  hb_buffer_guess_segment_properties(buf)
  hb_shape(hbFont, buf, nil, 0)
  var count: cuint
  let infos = hb_buffer_get_glyph_infos(buf, addr count)
  let positions = hb_buffer_get_glyph_positions(buf, addr count)
  var glyphs = newSeq[cairo_glyph_t](count.int)
  var penX = 0.0
  for i in 0 ..< count.int:
    glyphs[i].index = culong(infos[i].codepoint)
    glyphs[i].x = 10.0 + penX + float(positions[i].xOffset) / 1024.0
    glyphs[i].y = 40.0 + float(positions[i].yOffset) / 1024.0
    penX += float(positions[i].xAdvance) / 1024.0
  cairo_set_source_rgba(cr, 0, 0, 0, 1)
  cairo_show_glyphs(cr, addr glyphs[0], count.cint)
  hb_buffer_destroy(buf)
  let data = cairo_image_surface_get_data(surf)
  var dark = 0
  for i in 0 ..< (200 * 60):
    if (data[i] and 0xff) < 128: inc dark
  echo "glyph_count=", count, " dark_px=", dark
  if count >= 2 and dark > 100:
    echo "text rendering OK"
  else:
    echo "text rendering FAILED"

main()
