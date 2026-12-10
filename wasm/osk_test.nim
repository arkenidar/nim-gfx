# wasm/osk_test.nim — on-screen-keyboard / viewport test for nim-gfx WASM.
#
# A single TextField widget pinned to the bottom of the window, plus a live
# readout of the browser viewport / keyboard metrics and the SDL window size.
# Use it to verify (on a phone) that opening the OSK shrinks the canvas and
# re-flows the field above the keyboard — and that the TextField widget's
# focus / blur / text / key handling all work through the OSK bridge.
#
# Build (from the nim-gfx repo root):
#   nim c -f --os:standalone --cpu:wasm32 -d:emscripten --threads:off \
#     -o:wasm/osk_test.js wasm/osk_test.nim
# Serve:
#   cd wasm && python3 -m http.server 8137   ->  http://<host>:8137/osk_test.html

import std/options
import gfx
import ui/layout
import ui/widgets

when defined(emscripten):
  {.passL: "--embed-file=wasm/DejaVuSans.ttf".}
  {.emit: "#include <emscripten.h>".}
  type EmCallbackFunc = proc() {.cdecl.}
  proc emscripten_set_main_loop(cb: EmCallbackFunc; fps: cint;
                                simulateInfiniteLoop: cint) {.importc, header: "emscripten.h", cdecl.}

  # Thin JS -> Nim bridge: read browser viewport/keyboard state directly so the
  # readout is ground truth (each getter is a one-liner over the browser API).
  proc jsInnerW(): int =
    {.emit: "`result` = (int)EM_ASM_INT({ return window.innerWidth; });".}
  proc jsInnerH(): int =
    {.emit: "`result` = (int)EM_ASM_INT({ return window.innerHeight; });".}
  proc jsVvH(): int =
    {.emit: "`result` = (int)EM_ASM_INT({ return window.visualViewport ? Math.round(window.visualViewport.height) : -1; });".}
  proc jsVvTop(): int =
    {.emit: "`result` = (int)EM_ASM_INT({ return window.visualViewport ? Math.round(window.visualViewport.offsetTop) : -1; });".}
  proc jsVkH(): int =
    {.emit: "`result` = (int)EM_ASM_INT({ return (navigator.virtualKeyboard && navigator.virtualKeyboard.boundingRect) ? Math.round(navigator.virtualKeyboard.boundingRect.height) : -1; });".}
  proc jsVkOv(): int =
    {.emit: "`result` = (int)EM_ASM_INT({ return (navigator.virtualKeyboard && navigator.virtualKeyboard.overlaysContent) ? 1 : 0; });".}
  proc jsCssH(): int =
    {.emit: "`result` = (int)EM_ASM_INT({ return Module.canvas ? Math.round(Module.canvas.getBoundingClientRect().height) : -1; });".}
  proc jsAttrH(): int =
    {.emit: "`result` = (int)EM_ASM_INT({ return Module.canvas ? Module.canvas.height : -1; });".}

var
  gWin: Window
  gRen: Renderer
  gField: TextField
  gTheme = defaultTheme()
  gW = 480
  gH = 800

const
  MARGIN = 8.0
  FIELD_H = 44.0

proc relayoutField() =
  gField.node = Node(kind: lkLeaf, hints: {hFillX})
  gField.node.rect = Rect(x: MARGIN, y: float(gH) - FIELD_H - MARGIN,
                           w: float(gW) - 2.0 * MARGIN, h: FIELD_H)

proc handleTap(x, y: float) =
  if hit(gField.node, x, y):
    if not gField.focused: gField.focus()
  else:
    if gField.focused: gField.blur()

proc render() {.cdecl.} =
  # Read the current window size each frame — updates on OSK open/close, resize,
  # and orientation change (windowSize() reads SDL_GetWindowSize directly).
  let (ww, wh) = windowSize(gWin)
  gW = ww; gH = wh
  relayoutField()

  while true:
    let m = pollEvent()
    if m.isNone: break
    let e = m.get
    case e.kind
    of evKeyDown: gField.handleKey(e.key)
    of evTextInput: gField.handleText(e.text)
    of evMouseDown:
      if e.button == btnLeft: handleTap(float(e.mouseX), float(e.mouseY))
    of evFingerDown:
      handleTap(e.fingerX, e.fingerY)
    else:
      discard

  # Declare the field's rect for the backend's touch -> keyboard hit-test.
  let r = gField.rect()
  setTextInputRegions([(r.x, r.y, r.w, r.h)])

  clear(gRen, gray(30))

  var y = 8.0
  drawText(gRen, 8, y, "SDL win: " & $gW & " x " & $gH, white(), 15)
  y += 22
  when defined(emscripten):
    drawText(gRen, 8, y,
      "inner=" & $jsInnerW() & "x" & $jsInnerH() &
      "  vvH=" & $jsVvH() & "  vvTop=" & $jsVvTop(), rgb(255, 215, 110), 12)
    y += 18
    drawText(gRen, 8, y,
      "vkH=" & $jsVkH() & "  ov=" & $jsVkOv() &
      "  cssH=" & $jsCssH() & "  attrH=" & $jsAttrH(), rgb(255, 215, 110), 12)
  else:
    drawText(gRen, 8, y, "native build (no browser metrics)", rgb(255, 215, 110), 12)
  y += 20
  drawText(gRen, 8, y, "focus: " & (if gField.focused: "YES" else: "no") &
    "   textlen=" & $gField.model.text.len &
    "   cursor=" & $gField.model.cursor &
    "   (tap the field below — opens the OSK)", rgb(140, 220, 140), 12)

  # The TextField widget, pinned to the bottom.
  draw(gTheme, gField, gRen)
  drawText(gRen, r.x, r.y - 15, "field: (" & $int(r.x) & "," & $int(r.y) & "," &
    $int(r.w) & "," & $int(r.h) & ")", rgb(150, 150, 160), 11)

  present(gRen)

proc main() =
  let (win, ren) = openWindow("osk test", 480, 800)
  gWin = win; gRen = ren
  gField = TextField(placeholder: "(tap to focus)", fontPx: 16.0)
  when defined(emscripten):
    emscripten_set_main_loop(render, 0, 1)
  else:
    render()  # one-shot for native/headless smoke checks

main()
