# freetype.nim — raw FreeType FFI subset (font loading for Cairo's glyph renderer).

proc FT_Init_FreeType*(library: ptr pointer): cint {.importc, cdecl.}
proc FT_New_Face*(library: pointer; filepathname: cstring; faceIndex: clong; face: ptr pointer): cint {.importc, cdecl.}
proc FT_Done_Face*(face: pointer): cint {.importc, cdecl.}
proc FT_Done_FreeType*(library: pointer): cint {.importc, cdecl.}

when defined(emscripten):
  const wasmDeps = "/home/arkenidar/wasm-deps/prefix"  # see wasm/deps-build.md
  {.passL: wasmDeps & "/lib/libfreetype.a".}
else:
  {.passL: "-lfreetype".}
