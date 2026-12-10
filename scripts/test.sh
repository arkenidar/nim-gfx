#!/usr/bin/env sh
# Headless test suite for nim-gfx: build + run the examples (--smoke) and check
# that text + shapes actually rasterize (via a PNG pixel assertion).
# Requires: nim, SDL2/Cairo/HarfBuzz/FreeType, python3 (Pillow).
set -e
cd "$(dirname "$0")/.."
export SDL_VIDEODRIVER=dummy   # headless: no display needed

echo "== hello (smoke) =="
nim c --hints:off examples/hello.nim
./examples/hello --smoke

echo "== textdemo (smoke) =="
nim c --hints:off examples/textdemo.nim
./examples/textdemo --smoke

echo "== layout (pure geometry) =="
nim c --hints:off tests/layout_test.nim
./tests/layout_test

echo "== textmodel (pure editing) =="
nim c --hints:off tests/textmodel_test.nim
./tests/textmodel_test

echo "== grapheme (UAX #29, Unicode GraphemeBreakTest) =="
nim c --hints:off tests/grapheme_test.nim
./tests/grapheme_test

echo "== text render regression =="
OUT="${TMPDIR:-/tmp}/nim-gfx-text_render.png"
nim c --hints:off tests/text_render.nim
./tests/text_render "$OUT"

python3 - "$OUT" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
px = list(im.getdata())
dark = sum(1 for r, g, b in px if r < 128 and g < 128 and b < 128)
red  = sum(1 for r, g, b in px if r > 150 and g < 80 and b < 80)
print(f"glyph_pixels={dark} shape_pixels={red}")
assert dark > 500, f"expected glyph pixels, got {dark}"
assert red > 500, f"expected shape pixels, got {red}"
print("pixel check OK")
PY

echo "ALL TESTS PASSED"
