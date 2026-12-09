# examples/layoutdemo.nim — responsive layout demo (no letterbox).
#
# A docked toolbar + a filling card grid, laid out with ui/layout and re-flowed
# on every resize. Unlike hello/textdemo, this does NOT call setLogicalSize, so
# there is no letterboxing: content fills the window in window pixels.
#
# Build:  nim c -r examples/layoutdemo.nim   (--smoke: one frame, then exit)
#         (Esc or window X to quit)

import std/options
import std/os
import gfx
import ui/layout

let leafColors = [
  rgb(90, 140, 255),   # blue
  rgb(255, 200, 60),   # amber
  rgb(255, 90, 90),    # red
  rgb(90, 200, 150),   # green
  rgb(200, 120, 255),  # purple
  rgb(90, 180, 220),   # cyan
]

var gLeafIdx = 0

proc buildTree(): Node =
  result = Node(kind: lkVertical, padL: 12.0, padR: 12.0, padT: 12.0, padB: 12.0, gapV: 8.0)

  let toolbar = Node(kind: lkHorizontal, hints: {hFillX}, gapH: 8.0)
  toolbar.children.add Node(kind: lkLeaf, minW: 90.0, minH: 28.0)
  toolbar.children.add Node(kind: lkLeaf, minW: 90.0, minH: 28.0)
  toolbar.children.add Node(kind: lkLeaf, hints: {hFillX}, minH: 28.0)  # spacer
  result.children.add toolbar

  let body = Node(kind: lkMatrix, hints: {hFillX, hFillY}, cols: 3, gapH: 8.0, gapV: 8.0)
  for i in 0 ..< 6:
    body.children.add Node(kind: lkLeaf, hints: {hFillX, hFillY, hFillCol, hFillRow})
  result.children.add body

proc drawNode(ren: Renderer; n: Node) =
  if n.kind == lkLeaf:
    let c = leafColors[gLeafIdx mod leafColors.len]
    inc gLeafIdx
    roundedRect(ren, n.rect.x, n.rect.y, n.rect.w, n.rect.h, 4.0, c)
  else:
    for ch in n.children:
      drawNode(ren, ch)

proc main() =
  let (win, ren) = openWindow("nim-gfx layout demo", 640, 480)
  let smoke = paramCount() >= 1 and paramStr(1) == "--smoke"

  let root = buildTree()
  var (ww, wh) = windowSize(win)
  applyLayout(root, Rect(x: 0.0, y: 0.0, w: float(ww), h: float(wh)))

  var running = true
  while running:
    while true:
      let maybe = pollEvent()
      if maybe.isNone: break
      let e = maybe.get
      case e.kind
      of evQuit: running = false
      of evKeyDown:
        if e.key == keyEscape: running = false
      of evResize:
        (ww, wh) = windowSize(win)
        applyLayout(root, Rect(x: 0.0, y: 0.0, w: float(ww), h: float(wh)))
      else: discard

    clear(ren, gray(24))
    gLeafIdx = 0
    drawNode(ren, root)
    drawText(ren, 12.0, float(wh) - 30.0, "responsive layout, no letterbox (resize the window)", rgb(150, 200, 150), 14)
    present(ren)
    if smoke: running = false

  close(win, ren)
  shutdown()

main()
