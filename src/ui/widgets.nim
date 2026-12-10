# ui/widgets.nim — nim-gfx's reusable widget layer (Button / TextField / Label /
# ScrollPane).
#
# Each widget bundles three concerns (in the spirit of HTML elements / QML
# components) plus its own state:
#   1. layout  — a `ui/layout` Node that participates in a screen's tree and
#                receives a `.rect`
#   2. drawing — a `draw` proc that renders the widget from its rect + state
#   3. input   — hit-testing via `ui/events` (a point -> this widget's rect)
#
# Immediate-mode (redrawn every frame); retained "instancing" is future work.

import std/strutils

import gfx
import ui/events
import ui/layout

type
  Theme* = object
    panel*: Color
    text*: Color
    muted*: Color
    accent*: Color
    accentDark*: Color
    fieldBg*: Color
    fieldBorder*: Color
    textDark*: Color
    error*: Color

  PushButton* = object
    node*: Node
    label*: string
    fontPx*: float
    enabled*: bool
    onClick*: proc()

  TextField* = object
    node*: Node
    text*: string
    placeholder*: string
    maxLen*: int
    uppercase*: bool
    focused*: bool
    fontPx*: float
    onSubmit*: proc()

  Label* = object
    node*: Node
    text*: string
    fontPx*: float
    centered*: bool
    wrap*: bool
    color*: Color

  ScrollPane* = object
    node*: Node
    scroll*: float   # offset from the bottom (0 = bottom, grows upward)
    contentH*: float # total content height (for clamping)

proc defaultTheme*(): Theme =
  Theme(
    panel:       rgb(0xFF, 0xFF, 0xFF),
    text:        rgb(0x33, 0x38, 0x3F),
    muted:       rgb(0x78, 0x80, 0x8C),
    accent:      rgb(0x4A, 0x7F, 0xD6),
    accentDark:  rgb(0x3D, 0x6F, 0xC2),
    fieldBg:     rgb(0xFF, 0xFF, 0xFF),
    fieldBorder: rgb(0xD3, 0xD9, 0xE2),
    textDark:    rgb(0x2F, 0x34, 0x3B),
    error:       rgb(0xC0, 0x30, 0x30),
  )

# --- shared helpers -----------------------------------------------------------

proc hit*(n: Node; x, y: float): bool =
  hitRect(x, y, n.rect.x, n.rect.y, n.rect.w, n.rect.h)

proc textW*(ren: Renderer; text: string; px: float): float =
  float(textSize(ren, text, px)[0])

proc textH*(ren: Renderer; text: string; px: float): float =
  float(textSize(ren, text, px)[1])

proc fillBordered*(ren: Renderer; r: Rect; bc, fill: Color; t: float = 2.0) =
  fillRect(ren, r.x, r.y, r.w, r.h, bc)
  fillRect(ren, r.x + t, r.y + t, r.w - 2.0 * t, r.h - 2.0 * t, fill)

proc drawCenteredIn*(ren: Renderer; r: Rect; text: string; px: float; c: Color) =
  let w = textW(ren, text, px)
  let h = textH(ren, text, px)
  drawText(ren, r.x + (r.w - w) / 2.0, r.y + (r.h - h) / 2.0, text, c, px)

# --- PushButton ---------------------------------------------------------------

proc draw*(th: Theme; b: PushButton; ren: Renderer) =
  let r = b.node.rect
  let bc = if b.enabled: th.accentDark else: th.muted
  let fill = if b.enabled: th.accent else: th.muted
  fillBordered(ren, r, bc, fill, 2.0)
  drawCenteredIn(ren, r, b.label, b.fontPx, th.panel)

# --- TextField ----------------------------------------------------------------

proc draw*(th: Theme; f: TextField; ren: Renderer) =
  let r = f.node.rect
  fillBordered(ren, r, (if f.focused: th.accent else: th.fieldBorder), th.fieldBg, 2.0)
  setClipRect(ren, r.x + 6.0, r.y, r.w - 12.0, r.h)
  if f.text.len > 0:
    drawText(ren, r.x + 10.0, r.y + (r.h - f.fontPx) / 2.0, f.text, th.textDark, f.fontPx)
    if f.focused and (ticks() div 400) mod 2 == 0:
      let tw = textW(ren, f.text, f.fontPx)
      drawText(ren, r.x + 10.0 + tw + 1.0, r.y + (r.h - f.fontPx) / 2.0, "|",
               th.textDark, f.fontPx)
  else:
    drawText(ren, r.x + 10.0, r.y + (r.h - f.fontPx) / 2.0, f.placeholder,
             th.muted, f.fontPx)
  resetClip(ren)

proc insert*(f: var TextField; t: string) =
  ## Append text to a field, honouring maxLen and uppercase.
  if t.len == 0: return
  if f.maxLen > 0 and f.text.len >= f.maxLen: return
  var s = if f.uppercase: t.toUpperAscii() else: t
  if f.maxLen > 0 and f.text.len + s.len > f.maxLen:
    s.setLen(f.maxLen - f.text.len)
  f.text.add(s)

proc deleteLast*(s: var string) =
  ## Remove the last UTF-8 character (not just the last byte).
  if s.len == 0: return
  var i = s.len - 1
  while i > 0 and (uint8(s[i]) and 0xC0'u8) == 0x80'u8:
    dec i
  s.setLen(i)

# --- Label --------------------------------------------------------------------

proc draw*(th: Theme; l: Label; ren: Renderer) =
  let r = l.node.rect
  let c = if l.color.a == 0: th.text else: l.color
  if l.wrap:
    drawTextWrapped(ren, r.x, r.y, r.w, l.text, c, l.fontPx)
  elif l.centered:
    drawCenteredIn(ren, r, l.text, l.fontPx, c)
  else:
    drawText(ren, r.x + 10.0, r.y + (r.h - textH(ren, l.text, l.fontPx)) / 2.0,
             l.text, c, l.fontPx)

# --- ScrollPane ---------------------------------------------------------------

proc draw*(th: Theme; s: ScrollPane; ren: Renderer) =
  fillRect(ren, s.node.rect.x, s.node.rect.y, s.node.rect.w, s.node.rect.h, th.panel)

proc clampScroll*(s: var ScrollPane) =
  let maxScroll = max(0.0, s.contentH - s.node.rect.h)
  if s.scroll > maxScroll: s.scroll = maxScroll
  if s.scroll < 0.0: s.scroll = 0.0
