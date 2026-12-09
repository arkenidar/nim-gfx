# tests/layout_test.nim — pure geometry tests for ui/layout (headless, no SDL).
#
# Run:  nim c -r tests/layout_test.nim   (exits non-zero on any failed assert)

import ui/layout

proc eq(a, b: float): bool =
  abs(a - b) < 1e-6

template check(cond: bool) =
  if not cond:
    echo "FAILED: line ", instantiationInfo().line
    quit(1)

# --- 1. vertical frame: two fill-X children stack top-to-bottom ---------------
block:
  let root = Node(kind: lkVertical)
  let a = Node(kind: lkLeaf, hints: {hFillX}, minW: 10.0, minH: 20.0)
  let b = Node(kind: lkLeaf, hints: {hFillX}, minW: 10.0, minH: 30.0)
  root.children = @[a, b]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.x, 0.0) and eq(a.rect.y, 0.0) and eq(a.rect.w, 100.0) and eq(a.rect.h, 20.0)
  check eq(b.rect.x, 0.0) and eq(b.rect.y, 20.0) and eq(b.rect.w, 100.0) and eq(b.rect.h, 30.0)

# --- 2. horizontal frame with gaps -------------------------------------------
block:
  let root = Node(kind: lkHorizontal, gapH: 10.0)
  let a = Node(kind: lkLeaf, minW: 30.0, minH: 10.0)
  let b = Node(kind: lkLeaf, minW: 40.0, minH: 10.0)
  root.children = @[a, b]
  layout(root, Rect(x: 0.0, y: 0.0, w: 200.0, h: 50.0))
  check eq(a.rect.x, 0.0) and eq(a.rect.w, 30.0)
  check eq(b.rect.x, 40.0) and eq(b.rect.w, 40.0)

# --- 3. horizontal centering within a vertical packer slot -------------------
block:
  let root = Node(kind: lkVertical)
  let a = Node(kind: lkLeaf, hints: {hCenterX}, minW: 20.0, minH: 20.0)
  root.children = @[a]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.x, 40.0) and eq(a.rect.y, 0.0)

# --- 3b. vertical centering within a horizontal packer slot ------------------
block:
  let root = Node(kind: lkHorizontal)
  let a = Node(kind: lkLeaf, hints: {hCenterY}, minW: 20.0, minH: 20.0)
  root.children = @[a]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.x, 0.0) and eq(a.rect.y, 40.0)

# --- 4. right alignment within a vertical packer slot ------------------------
block:
  let root = Node(kind: lkVertical)
  let a = Node(kind: lkLeaf, hints: {hRight}, minW: 20.0, minH: 20.0)
  root.children = @[a]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.x, 80.0) and eq(a.rect.y, 0.0)

# --- 4b. bottom alignment within a horizontal packer slot --------------------
block:
  let root = Node(kind: lkHorizontal)
  let a = Node(kind: lkLeaf, hints: {hBottom}, minW: 20.0, minH: 20.0)
  root.children = @[a]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.x, 0.0) and eq(a.rect.y, 80.0)

# --- 5. matrix 2x2 with filling cells ----------------------------------------
block:
  let root = Node(kind: lkMatrix, cols: 2)
  for i in 0 ..< 4:
    root.children.add Node(kind: lkLeaf, hints: {hFillX, hFillY, hFillCol, hFillRow})
  layout(root, Rect(x: 0.0, y: 0.0, w: 200.0, h: 100.0))
  check eq(root.children[0].rect.x, 0.0)   and eq(root.children[0].rect.y, 0.0)
  check eq(root.children[0].rect.w, 100.0) and eq(root.children[0].rect.h, 50.0)
  check eq(root.children[1].rect.x, 100.0) and eq(root.children[1].rect.y, 0.0)
  check eq(root.children[2].rect.x, 0.0)   and eq(root.children[2].rect.y, 50.0)
  check eq(root.children[3].rect.x, 100.0) and eq(root.children[3].rect.y, 50.0)

# --- 6. padding insets -------------------------------------------------------
block:
  let root = Node(kind: lkVertical, padL: 10.0, padR: 10.0, padT: 5.0, padB: 5.0)
  let a = Node(kind: lkLeaf, hints: {hFillX, hFillY})
  root.children = @[a]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.x, 10.0) and eq(a.rect.y, 5.0) and eq(a.rect.w, 80.0) and eq(a.rect.h, 90.0)

# --- 7. fixed size override --------------------------------------------------
block:
  let root = Node(kind: lkVertical)
  let a = Node(kind: lkLeaf, hints: {hFixW, hFixH, hCenterX}, fixedW: 50.0, fixedH: 30.0)
  root.children = @[a]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.w, 50.0) and eq(a.rect.h, 30.0)
  check eq(a.rect.x, 25.0) and eq(a.rect.y, 0.0)

# --- 8. bottom dock + fill spacer --------------------------------------------
block:
  let root = Node(kind: lkVertical)
  let top = Node(kind: lkLeaf, hints: {hFillX}, minH: 10.0)
  let bottom = Node(kind: lkLeaf, hints: {hFillX, hSideBottom}, minH: 10.0)
  let fill = Node(kind: lkLeaf, hints: {hFillX, hFillY})
  root.children = @[top, bottom, fill]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(top.rect.y, 0.0)  and eq(top.rect.h, 10.0)
  check eq(bottom.rect.y, 90.0) and eq(bottom.rect.h, 10.0)
  check eq(fill.rect.y, 10.0) and eq(fill.rect.h, 80.0)

# --- 9. uniform width packing -------------------------------------------------
block:
  let root = Node(kind: lkVertical, uniformW: true)
  let a = Node(kind: lkLeaf, minW: 30.0, minH: 10.0)
  let b = Node(kind: lkLeaf, minW: 50.0, minH: 10.0)
  root.children = @[a, b]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.w, 50.0) and eq(b.rect.w, 50.0)

# --- 10. max width + centering ----------------------------------------------
block:
  let root = Node(kind: lkVertical)
  let a = Node(kind: lkLeaf, hints: {hFillX, hCenterX}, minH: 10.0, maxW: 50.0)
  root.children = @[a]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.w, 50.0) and eq(a.rect.x, 25.0)

# --- 11. max height + centering ---------------------------------------------
block:
  let root = Node(kind: lkHorizontal)
  let a = Node(kind: lkLeaf, hints: {hFillY, hCenterY}, minW: 10.0, maxH: 30.0)
  root.children = @[a]
  layout(root, Rect(x: 0.0, y: 0.0, w: 100.0, h: 100.0))
  check eq(a.rect.h, 30.0) and eq(a.rect.y, 35.0)

echo "layout_test OK"
