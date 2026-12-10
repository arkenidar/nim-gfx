# ui/grapheme.nim — UAX #29 extended grapheme cluster segmentation.
#
# Byte-offset API over UTF-8 strings: graphemeBreaks() returns every cluster
# boundary; nextGraphemeBoundary()/prevGraphemeBoundary() step one cluster.
# Property tables live in grapheme_data.nim (generated from Unicode 16.0.0).

import ./grapheme_data

proc inRanges(cp: int32; ranges: openArray[(int32, int32)]): bool =
  var lo = 0
  var hi = ranges.len
  while lo < hi:
    let mid = (lo + hi) shr 1
    let r = ranges[mid]
    if cp < r[0]: hi = mid
    elif cp > r[1]: lo = mid + 1
    else: return true
  false

# --- GCB property predicates (UAX #29) ----------------------------------------

proc isControl(cp: int32): bool {.inline.} = inRanges(cp, gcbControl)
proc isCR(cp: int32): bool {.inline.} = cp == 0x0D'i32
proc isLF(cp: int32): bool {.inline.} = cp == 0x0A'i32
proc isExtend(cp: int32): bool {.inline.} = inRanges(cp, gcbExtend)
proc isZWJ(cp: int32): bool {.inline.} = cp == 0x200D'i32
proc isRegionalIndicator(cp: int32): bool {.inline.} = inRanges(cp, gcbRegionalIndicator)
proc isPrepend(cp: int32): bool {.inline.} = inRanges(cp, gcbPrepend)
proc isSpacingMark(cp: int32): bool {.inline.} = inRanges(cp, gcbSpacingMark)
proc isL(cp: int32): bool {.inline.} = inRanges(cp, gcbL)
proc isV(cp: int32): bool {.inline.} = inRanges(cp, gcbV)
proc isT(cp: int32): bool {.inline.} = inRanges(cp, gcbT)
proc isLV(cp: int32): bool {.inline.} = inRanges(cp, gcbLV)
proc isLVT(cp: int32): bool {.inline.} = inRanges(cp, gcbLVT)
proc isExtPicto(cp: int32): bool {.inline.} = inRanges(cp, extPicto)
# Indic Conjunct Break (UAX #29 GB9c)
proc isIncbConsonant(cp: int32): bool {.inline.} = inRanges(cp, incbConsonant)
proc isIncbLinker(cp: int32): bool {.inline.} = inRanges(cp, incbLinker)
proc isIncbExtend(cp: int32): bool {.inline.} = inRanges(cp, incbExtend)

# --- UTF-8 decode -------------------------------------------------------------

proc decodeCp(s: string; i: int): (int32, int) =
  let b0 = ord(s[i])
  if b0 < 0x80:
    (int32(b0), 1)
  elif b0 < 0xE0:
    (int32(((b0 and 0x1F) shl 6) or (ord(s[i+1]) and 0x3F)), 2)
  elif b0 < 0xF0:
    (int32(((b0 and 0x0F) shl 12) or ((ord(s[i+1]) and 0x3F) shl 6) or
           (ord(s[i+2]) and 0x3F)), 3)
  else:
    (int32(((b0 and 0x07) shl 18) or ((ord(s[i+1]) and 0x3F) shl 12) or
           ((ord(s[i+2]) and 0x3F) shl 6) or (ord(s[i+3]) and 0x3F)), 4)

# --- GB rules -----------------------------------------------------------------

proc noBreak(cps: openArray[int32]; cur: int32): bool =
  ## cps = the codepoints of the cluster so far (non-empty); cur = the next cp.
  ## True when there is NO grapheme break between cps[^1] and cur (UAX #29).
  let prev = cps[cps.high]
  # GB3: CR x LF
  if prev == 0x0D'i32 and cur == 0x0A'i32: return true
  # GB4/GB5: (Control|CR|LF) always breaks (both sides)
  if isControl(prev) or isCR(prev) or isLF(prev): return false
  if isControl(cur) or isCR(cur) or isLF(cur): return false
  # GB6: L x (L|V|LV|LVT)
  if isL(prev) and (isL(cur) or isV(cur) or isLV(cur) or isLVT(cur)): return true
  # GB7: (LV|V) x (V|T)
  if (isLV(prev) or isV(prev)) and (isV(cur) or isT(cur)): return true
  # GB8: (LVT|T) x T
  if (isLVT(prev) or isT(prev)) and isT(cur): return true
  # GB9: x (Extend|ZWJ)
  if isExtend(cur) or isZWJ(cur): return true
  # GB9a: x SpacingMark
  if isSpacingMark(cur): return true
  # GB9b: Prepend x
  if isPrepend(prev): return true
  # GB9c: InCB_Consonant (InCB_Extend|InCB_Linker)* InCB_Linker
  #       (InCB_Extend|InCB_Linker)* x InCB_Consonant  (Indic conjuncts)
  if isIncbConsonant(cur):
    var p = cps.high
    while p >= 0 and not isIncbLinker(cps[p]):
      dec p
    if p >= 0:
      var tailOk = true
      for i in p + 1 .. cps.high:
        if not (isIncbExtend(cps[i]) or isIncbLinker(cps[i])):
          tailOk = false
          break
      if tailOk:
        var q = p - 1
        while q >= 0 and (isIncbExtend(cps[q]) or isIncbLinker(cps[q])):
          dec q
        if q >= 0 and isIncbConsonant(cps[q]):
          return true
  # GB11: ExtPicto Extend* ZWJ x ExtPicto
  if isExtPicto(cur) and isZWJ(prev):
    var j = cps.high - 1
    while j >= 0 and isExtend(cps[j]):
      dec j
    if j >= 0 and isExtPicto(cps[j]):
      return true
  # GB12/GB13: RI x RI when the preceding RI run is odd-length
  if isRegionalIndicator(prev) and isRegionalIndicator(cur):
    var riCount = 0
    var j = cps.high
    while j >= 0 and isRegionalIndicator(cps[j]):
      inc riCount
      dec j
    if riCount mod 2 == 1:
      return true
  false

# --- public API ---------------------------------------------------------------

proc graphemeBreaks*(s: string): seq[int] =
  ## Byte offsets of every grapheme cluster boundary (always starts with 0 and
  ## ends with s.len, ascending).
  result = @[0]
  var cps: seq[int32] = @[]
  var pos = 0
  while pos < s.len:
    let (cp, n) = decodeCp(s, pos)
    if cps.len > 0 and not noBreak(cps, cp):
      result.add(pos)
      cps.setLen(0)
    cps.add(cp)
    pos += n
  result.add(s.len)

proc nextGraphemeBoundary*(s: string; i: int): int =
  ## Smallest boundary strictly greater than i (s.len if none).
  for b in graphemeBreaks(s):
    if b > i: return b
  s.len

proc prevGraphemeBoundary*(s: string; i: int): int =
  ## Largest boundary strictly less than i (0 if none).
  result = 0
  for b in graphemeBreaks(s):
    if b < i: result = b
    else: break
