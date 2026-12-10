# tests/grapheme_test.nim — run Unicode's GraphemeBreakTest.txt against ui/grapheme.
import std/os
import std/strutils
import ui/grapheme

proc encodeCp(cp: int32): string =
  if cp < 0x80: result.add(char(cp))
  elif cp < 0x800:
    result.add(char(0xC0 or (cp shr 6)))
    result.add(char(0x80 or (cp and 0x3F)))
  elif cp < 0x10000:
    result.add(char(0xE0 or (cp shr 12)))
    result.add(char(0x80 or ((cp shr 6) and 0x3F)))
    result.add(char(0x80 or (cp and 0x3F)))
  else:
    result.add(char(0xF0 or (cp shr 18)))
    result.add(char(0x80 or ((cp shr 12) and 0x3F)))
    result.add(char(0x80 or ((cp shr 6) and 0x3F)))
    result.add(char(0x80 or (cp and 0x3F)))

var
  passed = 0
  failed = 0

proc runLine(tokens: seq[string]) =
  # tokens alternate: marker, codepoint, marker, codepoint, ..., marker
  var cps: seq[int32] = @[]
  var breaks: seq[bool] = @[]   # breaks[i] = break BEFORE cps[i] (and breaks[^1] = after last)
  var expectMarker = true
  for t in tokens:
    if expectMarker:
      breaks.add(t == "÷")
      expectMarker = false
    else:
      cps.add(int32(parseHexInt(t)))
      expectMarker = true
  # build the UTF-8 string + record each codepoint's byte offset
  var s = ""
  var offsets: seq[int] = @[]
  for cp in cps:
    offsets.add(s.len)
    s.add(encodeCp(cp))
  # expected boundary byte offsets (breaks[i] => offset of cps[i], or s.len at end)
  var expected: seq[int] = @[]
  for i in 0 .. cps.len:
    if breaks[i]:
      expected.add(if i < cps.len: offsets[i] else: s.len)
  let actual = graphemeBreaks(s)
  if expected == actual:
    inc passed
  else:
    inc failed
    echo "FAIL: ", tokens.join(" ")
    echo "  expected ", expected
    echo "  actual   ", actual

proc main() =
  let path = if paramCount() >= 1: paramStr(1) else: "tests/data/GraphemeBreakTest.txt"
  let content = readFile(path)
  for line in content.splitLines():
    let stripped = line.split('#')[0].strip()
    if stripped.len == 0: continue
    runLine(stripped.splitWhitespace())
  echo "grapheme tests: ", passed, " passed, ", failed, " failed"
  if failed > 0: quit(1)

main()
