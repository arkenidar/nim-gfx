# gfx_cairo_sdl2.nim — Cairo software backend on the SDL2 shell.
#
# Draws with Cairo into an in-memory ARGB32 image surface, then blits it into
# the SDL2 window as a texture. This file is `include`d by gfx.nim, so it must
# NOT import gfx.nim itself: the public types are already in scope.

import ./sdl2
import ./cairo
import ./harfbuzz
import ./freetype
import std/strutils
include sdl2_events  # pollEvent*, toKey, toButton

const PI = 3.14159265358979323846

var gHasWM = false  # cached: a WM is managing the window (detected at runtime)

type
  CairoRendererObj = object
    sdlRenderer: ptr SDL_Renderer
    texture: ptr SDL_Texture
    surface: ptr cairo_surface_t
    cr: ptr cairo_t
    window: ptr SDL_Window
    width, height: int

proc toR(r: Renderer): ptr CairoRendererObj =
  cast[ptr CairoRendererObj](r)

proc openWindow*(title: string; w, h: int): (Window, Renderer) =
  let (win, ren) = initSdl2Window(title, w, h)
  if termuxDetected():
    # Fill the screen: maximize under a WM, or size to the display without one.
    gHasWM = sdl2WmPresent(win)
    if gHasWM:
      SDL_MaximizeWindow(win)
    else:
      var dm: SDL_DisplayMode
      if SDL_GetCurrentDisplayMode(0, addr dm) == 0 and dm.w > 0 and dm.h > 0:
        SDL_SetWindowSize(win, dm.w, dm.h)
        SDL_SetWindowPosition(win, SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED)
  let tex = SDL_CreateTexture(ren, SDL_PIXELFORMAT_ARGB8888,
    SDL_TEXTUREACCESS_STREAMING, cint(w), cint(h))
  if tex.isNil:
    SDL_DestroyRenderer(ren)
    SDL_DestroyWindow(win)
    sdl2Shutdown()
    raise newException(IOError, "SDL_CreateTexture failed: " & $SDL_GetError())
  let surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, cint(w), cint(h))
  let cr = cairo_create(surface)
  let obj = create(CairoRendererObj)
  obj.sdlRenderer = ren
  obj.texture = tex
  obj.surface = surface
  obj.cr = cr
  obj.window = win
  obj.width = w
  obj.height = h
  gWinW = w; gWinH = h
  when defined(emscripten):
    nim_gfx_init_keyboard()
  (cast[Window](win), cast[Renderer](obj))

proc close*(w: Window; r: Renderer) =
  let o = toR(r)
  if o != nil:
    if o.cr != nil: cairo_destroy(o.cr)
    if o.surface != nil: cairo_surface_destroy(o.surface)
    if o.texture != nil: SDL_DestroyTexture(o.texture)
    if o.sdlRenderer != nil: SDL_DestroyRenderer(o.sdlRenderer)
    dealloc(cast[pointer](o))
  if w != nil: SDL_DestroyWindow(cast[ptr SDL_Window](w))

proc shutdown*() =
  sdl2Shutdown()

proc setTextInputRegions*(regions: openArray[(float, float, float, float)]) =
  ## Declare the text-input regions (the rects of the app's text fields, in
  ## logical coordinates). On WASM this lets the backend open the on-screen
  ## keyboard only when a tap lands inside one. No-op on other targets.
  when defined(emscripten):
    gTextRegions = @regions

proc startTextInput*() =
  ## Enable text input. On Android/Termux this shows the on-screen keyboard.
  ## On WASM the keyboard is opened by the synchronous touch handler in the JS
  ## shim (see sdl2_events.nim), so this is a no-op there.
  when not defined(emscripten):
    SDL_StartTextInput()

proc stopTextInput*() =
  ## Disable text input — hides the on-screen keyboard.
  when defined(emscripten):
    nim_gfx_blur_keyboard()
  else:
    SDL_StopTextInput()

proc setSource(r: Renderer; c: Color) =
  cairo_set_source_rgba(toR(r).cr,
    float(c.r) / 255.0, float(c.g) / 255.0, float(c.b) / 255.0, float(c.a) / 255.0)

proc clear*(r: Renderer; c: Color) =
  let o = toR(r)
  let cr = o.cr
  setSource(r, c)
  cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE)
  cairo_identity_matrix(cr)
  cairo_reset_clip(cr)   # a leaked clip from a previous frame must not persist
  cairo_paint(cr)
  cairo_set_operator(cr, CAIRO_OPERATOR_OVER)
  if gLogW > 0.0 and gLogH > 0.0 and o.width > 0 and o.height > 0:
    let s = min(float(o.width) / gLogW, float(o.height) / gLogH)
    cairo_translate(cr, (float(o.width) - gLogW * s) / 2.0, (float(o.height) - gLogH * s) / 2.0)
    cairo_scale(cr, s, s)

proc fillRect*(r: Renderer; x, y, w, h: float; c: Color) =
  let cr = toR(r).cr
  setSource(r, c)
  cairo_rectangle(cr, x, y, w, h)
  cairo_fill(cr)

proc drawLine*(r: Renderer; x1, y1, x2, y2: float; c: Color) =
  let cr = toR(r).cr
  setSource(r, c)
  cairo_set_line_width(cr, 1.0)
  cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
  cairo_move_to(cr, x1, y1)
  cairo_line_to(cr, x2, y2)
  cairo_stroke(cr)

proc drawCircle*(r: Renderer; cx, cy, radius: float; c: Color) =
  let cr = toR(r).cr
  setSource(r, c)
  cairo_arc(cr, cx, cy, radius, 0.0, 2.0 * PI)
  cairo_fill(cr)

proc drawCircleOutline*(r: Renderer; cx, cy, radius: float; c: Color) =
  let cr = toR(r).cr
  setSource(r, c)
  cairo_set_line_width(cr, 1.0)
  cairo_arc(cr, cx, cy, radius, 0.0, 2.0 * PI)
  cairo_stroke(cr)

proc roundedRect*(r: Renderer; x, y, w, h, radius: float; c: Color) =
  let cr = toR(r).cr
  let rad = min(radius, min(w, h) / 2.0)
  setSource(r, c)
  cairo_move_to(cr, x + rad, y)
  cairo_line_to(cr, x + w - rad, y)
  cairo_arc(cr, x + w - rad, y + rad, rad, -PI / 2.0, 0.0)
  cairo_line_to(cr, x + w, y + h - rad)
  cairo_arc(cr, x + w - rad, y + h - rad, rad, 0.0, PI / 2.0)
  cairo_line_to(cr, x + rad, y + h)
  cairo_arc(cr, x + rad, y + h - rad, rad, PI / 2.0, PI)
  cairo_line_to(cr, x, y + rad)
  cairo_arc(cr, x + rad, y + rad, rad, PI, 3.0 * PI / 2.0)
  cairo_close_path(cr)
  cairo_fill(cr)

proc polygon*(r: Renderer; points: openArray[(float, float)]; c: Color) =
  ## Filled polygon through `points`: move to the first, line-to the rest,
  ## close the path and fill.
  if points.len < 3: return
  let cr = toR(r).cr
  setSource(r, c)
  cairo_move_to(cr, points[0][0], points[0][1])
  for i in 1 ..< points.len:
    cairo_line_to(cr, points[i][0], points[i][1])
  cairo_close_path(cr)
  cairo_fill(cr)

proc polyline*(r: Renderer; points: openArray[(float, float)]; c: Color; width: float = 1.0) =
  ## Stroked open path through `points` with the given line width.
  if points.len < 2: return
  let cr = toR(r).cr
  setSource(r, c)
  cairo_set_line_width(cr, width)
  cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
  cairo_move_to(cr, points[0][0], points[0][1])
  for i in 1 ..< points.len:
    cairo_line_to(cr, points[i][0], points[i][1])
  cairo_stroke(cr)

proc arc*(r: Renderer; cx, cy, radius, a1, a2: float; c: Color; filled: bool = true; width: float = 1.0) =
  ## Arc segment (angles in radians). Filled draws a pie wedge (closed through
  ## the center); non-filled strokes an open arc with the given line width.
  let cr = toR(r).cr
  setSource(r, c)
  if filled:
    cairo_move_to(cr, cx, cy)
    cairo_arc(cr, cx, cy, radius, a1, a2)
    cairo_close_path(cr)
    cairo_fill(cr)
  else:
    cairo_set_line_width(cr, width)
    cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
    cairo_arc(cr, cx, cy, radius, a1, a2)
    cairo_stroke(cr)

proc moveTo*(r: Renderer; x, y: float) =
  ## Begin a new subpath at (x, y) (moves the current point without drawing).
  cairo_move_to(toR(r).cr, x, y)

proc lineTo*(r: Renderer; x, y: float) =
  ## Append a straight line from the current point to (x, y).
  cairo_line_to(toR(r).cr, x, y)

proc arcTo*(r: Renderer; cx, cy, radius, a1, a2: float) =
  ## Append a circular arc (center + radius + angles in radians) to the path.
  cairo_arc(toR(r).cr, cx, cy, radius, a1, a2)

proc closePath*(r: Renderer) =
  ## Close the current subpath with a straight line back to its start point.
  cairo_close_path(toR(r).cr)

proc fillPath*(r: Renderer; c: Color) =
  ## Fill the current path (implicitly closing open subpaths) with colour `c`.
  setSource(r, c)
  cairo_fill(toR(r).cr)

proc strokePath*(r: Renderer; c: Color; width: float = 1.0) =
  ## Stroke the current path with colour `c` and the given line width.
  let cr = toR(r).cr
  setSource(r, c)
  cairo_set_line_width(cr, width)
  cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
  cairo_stroke(cr)

proc present*(r: Renderer) =
  let o = toR(r)
  if termuxDetected():
    if not gHasWM and sdl2WmPresent(o.window):
      gHasWM = true  # borders appeared → a WM is managing the window
    if gHasWM:
      # Keep the window maximized (fills the screen) — covers startup, rotation
      # and exiting fullscreen, all of which can drop the maximized state.
      let flags = SDL_GetWindowFlags(o.window)
      if (flags and SDL_WINDOW_FULLSCREEN) == 0'u32 and
         (flags and SDL_WINDOW_MAXIMIZED) == 0'u32:
        SDL_MaximizeWindow(o.window)
    else:
      # No WM: manually resize to the display and center.
      var dm: SDL_DisplayMode
      if SDL_GetCurrentDisplayMode(0, addr dm) == 0 and dm.w > 0 and dm.h > 0:
        var cw, ch: cint
        SDL_GetWindowSize(o.window, addr cw, addr ch)
        if cw != dm.w or ch != dm.h:
          SDL_SetWindowSize(o.window, dm.w, dm.h)
          SDL_SetWindowPosition(o.window, SDL_WINDOWPOS_CENTERED,
            SDL_WINDOWPOS_CENTERED)
  var ww, wh: cint
  SDL_GetWindowSize(cast[ptr SDL_Window](o.window), addr ww, addr wh)
  # Guard against a zero/negative size (e.g. mid-OSK transition): a 0-size
  # cairo surface would be nil and every subsequent call would crash.
  if ww <= 0 or wh <= 0: return
  if int(ww) != o.width or int(wh) != o.height:
    # Recreate the framebuffer for the new size, but only swap in the new
    # resources after all of them succeed (so we never leave a nil surface or
    # texture behind if a mid-resize allocation fails).
    let nt = SDL_CreateTexture(o.sdlRenderer, SDL_PIXELFORMAT_ARGB8888,
      SDL_TEXTUREACCESS_STREAMING, ww, wh)
    let ns = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, ww, wh)
    if nt.isNil or ns.isNil:
      if nt != nil: SDL_DestroyTexture(nt)
      if ns != nil: cairo_surface_destroy(ns)
      return  # keep the old frame; retry next present()
    if o.cr != nil: cairo_destroy(o.cr)
    if o.surface != nil: cairo_surface_destroy(o.surface)
    if o.texture != nil: SDL_DestroyTexture(o.texture)
    o.texture = nt
    o.surface = ns
    o.cr = cairo_create(ns)
    o.width = int(ww); o.height = int(wh)
    gWinW = int(ww); gWinH = int(wh)
  cairo_surface_flush(o.surface)
  let pixels = cairo_image_surface_get_data(o.surface)
  let stride = cairo_image_surface_get_stride(o.surface)
  discard SDL_UpdateTexture(o.texture, nil, pixels, cint(stride))
  discard SDL_RenderCopy(o.sdlRenderer, o.texture, nil, nil)
  SDL_RenderPresent(o.sdlRenderer)

proc setClipRect*(r: Renderer; x, y, w, h: float) =
  let cr = toR(r).cr
  cairo_rectangle(cr, x, y, w, h)
  cairo_clip(cr)

proc resetClip*(r: Renderer) =
  cairo_reset_clip(toR(r).cr)

# ---- text (HarfBuzz shaping + Cairo/FreeType rasterization — no Pango) ----
const
  HB_SCALE = 1024  # subpixel precision: 1em = size * HB_SCALE units

# Candidate DejaVu Sans paths (Linux + Termux). findFont() probes each with
# FT_New_Face; setFontFile() overrides with an explicit path.
const FONT_CANDIDATES = [
  "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",  # Debian/Ubuntu
  "/usr/share/fonts/TTF/DejaVuSans.ttf",              # Arch Linux
  "/data/data/com.termux/files/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",  # Termux
  "/data/data/com.termux/files/usr/share/fonts/TTF/DejaVuSans.ttf",              # Termux
]

var
  gFontPath = ""  # "" => auto-resolve; setFontFile() overrides
  gFtLib: pointer
  gFtFace: pointer
  gHbFont: ptr hb_font_t
  gFontFace: ptr cairo_font_face_t
  gFontInited = false

proc findFont(lib: pointer): string =
  ## Resolve the DejaVu Sans font file (by path — no fontconfig). Probes each
  ## candidate by opening it with FreeType.
  when defined(emscripten):
    return "/wasm/DejaVuSans.ttf"  # embedded via --embed-file
  else:
    if gFontPath.len > 0:
      var face: pointer
      if FT_New_Face(lib, gFontPath.cstring, 0, addr face) == 0:
        discard FT_Done_Face(face)
        return gFontPath
    for p in FONT_CANDIDATES:
      var face: pointer
      if FT_New_Face(lib, p.cstring, 0, addr face) == 0:
        discard FT_Done_Face(face)
        return p
    ""

proc setFontFile*(path: string) =
  ## Override the text font (call before the first drawText/textSize).
  gFontPath = path

proc ensureFont() =
  if gFontInited: return
  gFontInited = true
  if FT_Init_FreeType(addr gFtLib) != 0:
    raise newException(IOError, "FT_Init_FreeType failed")
  let font = findFont(gFtLib)
  if font.len == 0:
    raise newException(IOError, "no DejaVu Sans font found; call setFontFile()")
  if FT_New_Face(gFtLib, font.cstring, 0, addr gFtFace) != 0:
    raise newException(IOError, "FT_New_Face failed: " & font)
  let blob = hb_blob_create_from_file(font.cstring)
  if blob.isNil:
    raise newException(IOError, "hb_blob_create_from_file failed: " & font)
  let face = hb_face_create(blob, 0)
  gHbFont = hb_font_create(face)
  hb_ot_font_set_funcs(gHbFont)
  gFontFace = cairo_ft_font_face_create_for_ft_face(gFtFace, 0)
  hb_face_destroy(face)
  hb_blob_destroy(blob)

proc setHbScale(size: float) =
  hb_font_set_scale(gHbFont, cint(size * float(HB_SCALE)), cint(size * float(HB_SCALE)))

proc drawText*(r: Renderer; x, y: float; text: string; c: Color; size: float = 12.0; family: string = "sans") =
  let cr = toR(r).cr
  ensureFont()
  setSource(r, c)
  cairo_set_font_face(cr, gFontFace)
  cairo_set_font_size(cr, size)
  setHbScale(size)
  let buf = hb_buffer_create()
  hb_buffer_add_utf8(buf, text.cstring, -1, 0, -1)
  hb_buffer_guess_segment_properties(buf)
  hb_shape(gHbFont, buf, nil, 0)
  var count: cuint
  let positions = hb_buffer_get_glyph_positions(buf, addr count)
  let infos = hb_buffer_get_glyph_infos(buf, addr count)
  var ext: hb_font_extents_t
  discard hb_font_get_h_extents(gHbFont, addr ext)
  let asc = float(ext.ascender) / float(HB_SCALE)
  var glyphs = newSeq[cairo_glyph_t](count.int)
  var penX = 0.0
  for i in 0 ..< count.int:
    glyphs[i].index = culong(infos[i].codepoint)
    glyphs[i].x = x + penX + float(positions[i].xOffset) / float(HB_SCALE)
    glyphs[i].y = y + asc + float(positions[i].yOffset) / float(HB_SCALE)
    penX += float(positions[i].xAdvance) / float(HB_SCALE)
  if count > 0:
    cairo_show_glyphs(cr, addr glyphs[0], count.cint)
  hb_buffer_destroy(buf)

proc textSize*(r: Renderer; text: string; size: float = 12.0; family: string = "sans"): (int, int) =
  ensureFont()
  setHbScale(size)
  let buf = hb_buffer_create()
  hb_buffer_add_utf8(buf, text.cstring, -1, 0, -1)
  hb_buffer_guess_segment_properties(buf)
  hb_shape(gHbFont, buf, nil, 0)
  var count: cuint
  let positions = hb_buffer_get_glyph_positions(buf, addr count)
  var w = 0.0
  for i in 0 ..< count.int:
    w += float(positions[i].xAdvance) / float(HB_SCALE)
  var ext: hb_font_extents_t
  discard hb_font_get_h_extents(gHbFont, addr ext)
  let h = float(ext.ascender - ext.descender) / float(HB_SCALE)
  hb_buffer_destroy(buf)
  (int(w + 0.5), int(h + 0.5))

proc drawTextWrapped*(r: Renderer; x, y, width: float; text: string; c: Color; size: float = 12.0; family: string = "sans") =
  let lh = float(textSize(r, " ", size, family)[1]) * 1.2
  let words = text.splitWhitespace()
  var lines: seq[string] = @[]
  var cur = ""
  for word in words:
    let cand = if cur.len > 0: cur & " " & word else: word
    if cur.len == 0 or float(textSize(r, cand, size, family)[0]) <= width:
      cur = cand
    else:
      lines.add(cur); cur = word
  if cur.len > 0: lines.add(cur)
  if lines.len == 0: lines.add("")
  for i in 0 ..< lines.len:
    drawText(r, x, y + float(i) * lh, lines[i], c, size, family)

proc windowSize*(w: Window): (int, int) =
  var ww, wh: cint
  SDL_GetWindowSize(cast[ptr SDL_Window](w), addr ww, addr wh)
  (int(ww), int(wh))

proc maximize*(w: Window) =
  SDL_MaximizeWindow(cast[ptr SDL_Window](w))

proc setFullscreen*(w: Window; fs: bool) =
  discard SDL_SetWindowFullscreen(cast[ptr SDL_Window](w), if fs: SDL_WINDOW_FULLSCREEN_DESKTOP else: 0'u32)

proc displaySize*(): (int, int) =
  ## Current display (screen) size in pixels; useful to size a window to fill
  ## the screen explicitly. Returns (0, 0) if the query fails.
  var dm: SDL_DisplayMode
  if SDL_GetCurrentDisplayMode(0, addr dm) == 0:
    (int(dm.w), int(dm.h))
  else:
    (0, 0)

proc ticks*(): int =
  sdl2Ticks()

proc savePng*(r: Renderer; path: string) =
  ## Write the current cairo frame (the software surface that gets blitted) to
  ## a PNG file. Useful for headless/parity tests (--shot).
  let o = toR(r)
  if o != nil and o.surface != nil:
    cairo_surface_flush(o.surface)
    discard cairo_surface_write_to_png(o.surface, path.cstring)
