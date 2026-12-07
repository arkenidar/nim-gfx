# harfbuzz.nim — raw HarfBuzz FFI subset (text shaping).
#
# Binding layer only: plain `importc` declarations and struct layouts. Used by
# the gfx text procs (shape with HarfBuzz, rasterize via Cairo/FreeType).

type
  hb_blob_t* = object
  hb_face_t* = object
  hb_font_t* = object
  hb_buffer_t* = object

  hb_glyph_info_t* {.bycopy.} = object
    codepoint*: uint32
    mask*: uint32
    cluster*: uint32
    var1*: uint32
    var2*: uint32

  hb_glyph_position_t* {.bycopy.} = object
    xAdvance*: int32
    yAdvance*: int32
    xOffset*: int32
    yOffset*: int32
    `var`*: uint32

  hb_font_extents_t* {.bycopy.} = object
    ascender*: int32
    descender*: int32
    lineGap*: int32
    reserved9*: int32
    reserved8*: int32
    reserved7*: int32
    reserved6*: int32
    reserved5*: int32
    reserved4*: int32
    reserved3*: int32
    reserved2*: int32
    reserved1*: int32

proc hb_blob_create_from_file*(path: cstring): ptr hb_blob_t {.importc, cdecl.}
proc hb_face_create*(blob: ptr hb_blob_t; index: cuint): ptr hb_face_t {.importc, cdecl.}
proc hb_font_create*(face: ptr hb_face_t): ptr hb_font_t {.importc, cdecl.}
proc hb_ot_font_set_funcs*(font: ptr hb_font_t) {.importc, cdecl.}
proc hb_font_set_scale*(font: ptr hb_font_t; xScale, yScale: cint) {.importc, cdecl.}
proc hb_font_get_h_extents*(font: ptr hb_font_t; metrics: ptr hb_font_extents_t): cint {.importc, cdecl.}
proc hb_buffer_create*(): ptr hb_buffer_t {.importc, cdecl.}
proc hb_buffer_add_utf8*(buf: ptr hb_buffer_t; text: cstring; textLen: cint; itemOffset: cuint; itemLen: cint) {.importc, cdecl.}
proc hb_buffer_guess_segment_properties*(buf: ptr hb_buffer_t) {.importc, cdecl.}
proc hb_shape*(font: ptr hb_font_t; buf: ptr hb_buffer_t; features: pointer; numFeatures: cuint) {.importc, cdecl.}
proc hb_buffer_get_glyph_infos*(buf: ptr hb_buffer_t; length: ptr cuint): ptr UncheckedArray[hb_glyph_info_t] {.importc, cdecl.}
proc hb_buffer_get_glyph_positions*(buf: ptr hb_buffer_t; length: ptr cuint): ptr UncheckedArray[hb_glyph_position_t] {.importc, cdecl.}
proc hb_blob_destroy*(blob: ptr hb_blob_t) {.importc, cdecl.}
proc hb_face_destroy*(face: ptr hb_face_t) {.importc, cdecl.}
proc hb_font_destroy*(font: ptr hb_font_t) {.importc, cdecl.}
proc hb_buffer_destroy*(buf: ptr hb_buffer_t) {.importc, cdecl.}

when defined(emscripten):
  const wasmDeps = "/home/arkenidar/wasm-deps/prefix"  # see wasm/deps-build.md
  {.passL: wasmDeps & "/lib/libharfbuzz.a -lc++".}
else:
  {.passL: "-lharfbuzz".}
