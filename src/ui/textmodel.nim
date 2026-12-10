# ui/textmodel.nim — pure text-editing model (buffer + cursor + selection).
#
# No gfx/OSK/rendering deps: a byte-indexed cursor with grapheme-cluster-aware
# movement (UAX #29, see ui/grapheme), selection (anchor + cursor), insert/delete,
# and maxLen/uppercase transforms. The TextField widget wraps this; tests
# exercise it headlessly.

import std/strutils
import ./grapheme

type
  TextModel* = object
    text*: string
    cursor*: int      # byte index (UTF-8-aware movement)
    anchor*: int      # selection anchor; == cursor => no selection
    maxLen*: int      # 0 = unlimited
    uppercase*: bool

proc selectionStart*(m: TextModel): int =
  min(m.cursor, m.anchor)

proc selectionEnd*(m: TextModel): int =
  max(m.cursor, m.anchor)

proc hasSelection*(m: TextModel): bool =
  m.cursor != m.anchor

proc clearSelection*(m: var TextModel) =
  m.anchor = m.cursor

proc selectAll*(m: var TextModel) =
  m.anchor = 0
  m.cursor = m.text.len

proc moveLeft*(m: var TextModel) =
  m.cursor = if m.hasSelection: m.selectionStart
             else: prevGraphemeBoundary(m.text, m.cursor)
  m.anchor = m.cursor

proc moveRight*(m: var TextModel) =
  m.cursor = if m.hasSelection: m.selectionEnd
             else: nextGraphemeBoundary(m.text, m.cursor)
  m.anchor = m.cursor

proc moveHome*(m: var TextModel) =
  m.cursor = 0
  m.anchor = 0

proc moveEnd*(m: var TextModel) =
  m.cursor = m.text.len
  m.anchor = m.cursor

proc insert*(m: var TextModel; s: string) =
  var t = if m.uppercase: s.toUpperAscii() else: s
  let a = m.selectionStart
  let b = m.selectionEnd
  if m.maxLen > 0:
    let room = m.maxLen - (m.text.len - (b - a))
    if t.len > room:
      t = if room > 0: t[0 ..< room] else: ""
  if t.len == 0 and not m.hasSelection:
    return  # nothing to insert and nothing selected
  m.text = m.text[0 ..< a] & t & m.text[b ..< m.text.len]
  m.cursor = a + t.len
  m.anchor = m.cursor

proc deleteBackward*(m: var TextModel) =
  if m.hasSelection:
    let a = m.selectionStart
    let b = m.selectionEnd
    m.text = m.text[0 ..< a] & m.text[b ..< m.text.len]
    m.cursor = a
  elif m.cursor > 0:
    let p = prevGraphemeBoundary(m.text, m.cursor)
    m.text = m.text[0 ..< p] & m.text[m.cursor ..< m.text.len]
    m.cursor = p
  m.anchor = m.cursor

proc deleteForward*(m: var TextModel) =
  if m.hasSelection:
    let a = m.selectionStart
    let b = m.selectionEnd
    m.text = m.text[0 ..< a] & m.text[b ..< m.text.len]
    m.cursor = a
  elif m.cursor < m.text.len:
    let n = nextGraphemeBoundary(m.text, m.cursor)
    m.text = m.text[0 ..< m.cursor] & m.text[n ..< m.text.len]
  m.anchor = m.cursor

proc clear*(m: var TextModel) =
  ## Remove all text and reset cursor/selection (keeps maxLen/uppercase).
  m.text.setLen(0)
  m.cursor = 0
  m.anchor = 0
