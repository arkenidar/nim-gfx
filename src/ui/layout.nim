# ui/layout.nim — decoupled FOX-inspired layout engine (pure geometry).
#
# This module deliberately imports NOTHING from gfx: it only knows a tree,
# layout hints and rectangles, and it assigns geometry. Drawing (gfx) and
# hit-testing (ui/events) are separate concerns, so this engine can be reused
# by nim-gfx, rememe, or a future widget toolkit (e.g. nim-gui) unchanged.
#
# It is the Nim realization of FOX-LAYOUT-SPEC.md (hints + packer + matrix).

type
  Rect* = object
    x*, y*, w*, h*: float

  Hint* = enum
    hLeft, hRight, hCenterX,        # horizontal placement within a slot
    hTop, hBottom, hCenterY,        # vertical placement within a slot
    hFillX, hFillY,                 # grow/shrink along an axis
    hFixW, hFixH,                   # fixed size override (uses fixedW/fixedH)
    hSideTop, hSideBottom, hSideLeft, hSideRight,  # packer dock side
    hFillRow, hFillCol              # matrix stretch (whole row/column)

  Hints* = set[Hint]

  LayoutKind* = enum
    lkLeaf, lkVertical, lkHorizontal, lkMatrix, lkPacker

  Node* = ref object
    kind*: LayoutKind
    hints*: Hints
    rect*: Rect                    # assigned geometry (set by layout)
    minW*, minH*: float            # intrinsic/minimum size (leaves)
    fixedW*, fixedH*: float        # used with hFixW / hFixH
    maxW*, maxH*: float            # maximum size (0 = unlimited)
    padL*, padR*, padT*, padB*: float
    gapH*, gapV*: float
    cols*, rows*: int              # lkMatrix: cols>0 => BY_COLUMNS, rows>0 => BY_ROWS
    uniformW*, uniformH*: bool     # packer: equalize children width/height
    children*: seq[Node]
    dirty*: bool                   # reserved for deferred layout

# ---- helpers ---------------------------------------------------------------

proc alignX(slotW, w: float; hints: Hints): float =
  if hCenterX in hints: (slotW - w) / 2.0
  elif hRight in hints: slotW - w
  else: 0.0

proc alignY(slotH, h: float; hints: Hints): float =
  if hCenterY in hints: (slotH - h) / 2.0
  elif hBottom in hints: slotH - h
  else: 0.0

proc matrixDims(n: Node): (int, int) =
  ## (cols, rows) for a matrix node: fixed column count (BY_COLUMNS) wins,
  ## then fixed row count (BY_ROWS); otherwise a single column.
  let count = n.children.len
  if n.cols > 0:
    return (n.cols, (count + n.cols - 1) div n.cols)
  if n.rows > 0:
    return ((count + n.rows - 1) div n.rows, n.rows)
  (1, count)

# ---- measure (bottom-up default size) --------------------------------------

proc measureSize*(n: Node): (float, float) =
  ## How big `n` wants to be. Leaves report their intrinsic/fixed size;
  ## containers derive theirs from their children (+ padding + gaps).
  var w = 0.0
  var h = 0.0
  case n.kind
  of lkLeaf:
    w = n.minW; h = n.minH
    if hFixW in n.hints: w = n.fixedW
    if hFixH in n.hints: h = n.fixedH
    if n.maxW > 0.0 and w > n.maxW: w = n.maxW
    if n.maxH > 0.0 and h > n.maxH: h = n.maxH
    return (w, h)
  of lkVertical, lkPacker:
    for i in 0 ..< n.children.len:
      let (cw, ch) = measureSize(n.children[i])
      if cw > w: w = cw
      h += ch
    if n.children.len > 0: h += float(n.children.len - 1) * n.gapV
  of lkHorizontal:
    for i in 0 ..< n.children.len:
      let (cw, ch) = measureSize(n.children[i])
      w += cw
      if ch > h: h = ch
    if n.children.len > 0: w += float(n.children.len - 1) * n.gapH
  of lkMatrix:
    let (cols, _) = matrixDims(n)
    var colW = newSeq[float](cols)
    var rowH: seq[float] = @[]
    for i in 0 ..< n.children.len:
      let col = i mod cols
      let r = i div cols
      if r >= rowH.len: rowH.setLen(r + 1)
      let (cw, ch) = measureSize(n.children[i])
      if cw > colW[col]: colW[col] = cw
      if ch > rowH[r]: rowH[r] = ch
    for x in colW: w += x
    for x in rowH: h += x
    if colW.len > 0: w += float(colW.len - 1) * n.gapH
    if rowH.len > 0: h += float(rowH.len - 1) * n.gapV
  w += n.padL + n.padR
  h += n.padT + n.padB
  if w < n.minW: w = n.minW
  if h < n.minH: h = n.minH
  if n.maxW > 0.0 and w > n.maxW: w = n.maxW
  if n.maxH > 0.0 and h > n.maxH: h = n.maxH
  (w, h)

# ---- layout (top-down) -----------------------------------------------------

proc layout*(n: Node; avail: Rect)   # forward decl (mutual recursion below)

proc layoutPacker(n: Node; content: Rect; defaultSide: Hint) =
  var remaining = content
  for i in 0 ..< n.children.len:
    let c = n.children[i]

    var side = defaultSide
    if hSideTop in c.hints: side = hSideTop
    elif hSideBottom in c.hints: side = hSideBottom
    elif hSideLeft in c.hints: side = hSideLeft
    elif hSideRight in c.hints: side = hSideRight

    let (dw, dh) = measureSize(c)
    var w = dw
    var h = dh
    if hFixW in c.hints: w = c.fixedW
    if hFixH in c.hints: h = c.fixedH

    # Dock the child to its side, shrinking the remaining rectangle.
    # A fill hint along the dock axis absorbs the remaining space; the slot
    # already spans the full remaining extent on the perpendicular axis.
    var slot: Rect
    case side
    of hSideTop:
      if hFillY in c.hints: h = remaining.h
      if hFillX in c.hints: w = remaining.w
      slot = Rect(x: remaining.x, y: remaining.y, w: remaining.w, h: h)
      remaining.y += h + n.gapV
      remaining.h -= h + n.gapV
    of hSideBottom:
      if hFillY in c.hints: h = remaining.h
      if hFillX in c.hints: w = remaining.w
      slot = Rect(x: remaining.x, y: remaining.y + remaining.h - h, w: remaining.w, h: h)
      remaining.h -= h + n.gapV
    of hSideLeft:
      if hFillX in c.hints: w = remaining.w
      if hFillY in c.hints: h = remaining.h
      slot = Rect(x: remaining.x, y: remaining.y, w: w, h: remaining.h)
      remaining.x += w + n.gapH
      remaining.w -= w + n.gapH
    of hSideRight:
      if hFillX in c.hints: w = remaining.w
      if hFillY in c.hints: h = remaining.h
      slot = Rect(x: remaining.x + remaining.w - w, y: remaining.y, w: w, h: remaining.h)
      remaining.w -= w + n.gapH
    else:
      slot = Rect(x: remaining.x, y: remaining.y, w: remaining.w, h: h)

    if c.maxW > 0.0 and w > c.maxW: w = c.maxW
    if c.maxH > 0.0 and h > c.maxH: h = c.maxH

    layout(c, Rect(
      x: slot.x + alignX(slot.w, w, c.hints),
      y: slot.y + alignY(slot.h, h, c.hints),
      w: w, h: h))

  # Post-pass: uniform packing (equalize + keep alignment).
  if n.uniformW and n.children.len > 0:
    var mw = 0.0
    for c in n.children:
      if c.rect.w > mw: mw = c.rect.w
    for c in n.children:
      if hCenterX in c.hints: c.rect.x += (c.rect.w - mw) / 2.0
      elif hRight in c.hints: c.rect.x += c.rect.w - mw
      c.rect.w = mw
  if n.uniformH and n.children.len > 0:
    var mh = 0.0
    for c in n.children:
      if c.rect.h > mh: mh = c.rect.h
    for c in n.children:
      if hCenterY in c.hints: c.rect.y += (c.rect.h - mh) / 2.0
      elif hBottom in c.hints: c.rect.y += c.rect.h - mh
      c.rect.h = mh

proc layoutMatrix(n: Node; content: Rect) =
  let (cols, rows) = matrixDims(n)
  if cols <= 0 or rows <= 0: return

  # Column widths / row heights = max default size per line.
  var colW = newSeq[float](cols)
  var rowH = newSeq[float](rows)
  for i in 0 ..< n.children.len:
    let col = i mod cols
    let r = i div cols
    if r >= rows: break
    let (cw, ch) = measureSize(n.children[i])
    if cw > colW[col]: colW[col] = cw
    if ch > rowH[r]: rowH[r] = ch

  # A column/row is stretchable only if every cell in it agrees (FOX's rule).
  var colFill = newSeq[bool](cols)
  for col in 0 ..< cols: colFill[col] = true
  for i in 0 ..< n.children.len:
    if hFillCol notin n.children[i].hints: colFill[i mod cols] = false

  var rowFill = newSeq[bool](rows)
  for r in 0 ..< rows: rowFill[r] = true
  for i in 0 ..< n.children.len:
    if hFillRow notin n.children[i].hints: rowFill[i div cols] = false

  # Distribute extra space among stretchable columns/rows.
  var totalW = 0.0
  for x in colW: totalW += x
  totalW += float(cols - 1) * n.gapH
  let extraW = content.w - totalW
  if extraW > 0.0:
    var nFill = 0
    for col in 0 ..< cols:
      if colFill[col]: inc nFill
    if nFill > 0:
      let add = extraW / float(nFill)
      for col in 0 ..< cols:
        if colFill[col]: colW[col] += add

  var totalH = 0.0
  for x in rowH: totalH += x
  totalH += float(rows - 1) * n.gapV
  let extraH = content.h - totalH
  if extraH > 0.0:
    var nFill = 0
    for r in 0 ..< rows:
      if rowFill[r]: inc nFill
    if nFill > 0:
      let add = extraH / float(nFill)
      for r in 0 ..< rows:
        if rowFill[r]: rowH[r] += add

  # Cell origins.
  var xOff = newSeq[float](cols)
  var cx = content.x
  for col in 0 ..< cols:
    xOff[col] = cx
    cx += colW[col] + n.gapH
  var yOff = newSeq[float](rows)
  var cy = content.y
  for r in 0 ..< rows:
    yOff[r] = cy
    cy += rowH[r] + n.gapV

  # Place each child in its cell.
  for i in 0 ..< n.children.len:
    let col = i mod cols
    let r = i div cols
    if r >= rows: break
    let c = n.children[i]
    let cell = Rect(x: xOff[col], y: yOff[r], w: colW[col], h: rowH[r])
    let (dw, dh) = measureSize(c)
    var w = if hFillX in c.hints: cell.w else: dw
    var h = if hFillY in c.hints: cell.h else: dh
    if hFixW in c.hints: w = c.fixedW
    if hFixH in c.hints: h = c.fixedH
    if c.maxW > 0.0 and w > c.maxW: w = c.maxW
    if c.maxH > 0.0 and h > c.maxH: h = c.maxH
    layout(c, Rect(
      x: cell.x + alignX(cell.w, w, c.hints),
      y: cell.y + alignY(cell.h, h, c.hints),
      w: w, h: h))

proc layout*(n: Node; avail: Rect) =
  n.rect = avail
  let content = Rect(
    x: avail.x + n.padL,
    y: avail.y + n.padT,
    w: avail.w - n.padL - n.padR,
    h: avail.h - n.padT - n.padB)
  case n.kind
  of lkLeaf:
    discard
  of lkVertical:
    layoutPacker(n, content, hSideTop)
  of lkHorizontal:
    layoutPacker(n, content, hSideLeft)
  of lkPacker:
    layoutPacker(n, content, hSideTop)
  of lkMatrix:
    layoutMatrix(n, content)
  n.dirty = false

proc applyLayout*(root: Node; avail: Rect) =
  ## Lay out the whole tree against `avail` (typically the window rect).
  layout(root, avail)

proc recalc*(n: Node) =
  ## Mark the layout dirty. The current engine lays out immediately; the flag
  ## is reserved for a future retained/coalesced pass.
  n.dirty = true


