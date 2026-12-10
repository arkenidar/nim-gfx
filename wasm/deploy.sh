#!/usr/bin/env sh
# Assemble the deployable web/wasm/ staging tree (see DEPLOY.md for publishing).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/web/wasm"
REME="$ROOT/../rememe-for-nim"

mkdir -p "$OUT/gfx" "$OUT/rememe" "$OUT/osktest"

FONT="$ROOT/wasm/DejaVuSans.ttf"
if [ ! -f "$FONT" ]; then
  for src in /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf              /usr/share/fonts/TTF/DejaVuSans.ttf; do
    if [ -f "$src" ]; then cp "$src" "$FONT"; break; fi
  done
fi
[ -f "$FONT" ] || { echo "error: no DejaVu font found (copy one to $FONT)" >&2; exit 1; }

echo '== building nim-gfx demo =='

nim c -f --os:standalone --cpu:wasm32 -d:emscripten --threads:off \
  -o:"$ROOT/wasm/gfx_scene.js" "$ROOT/wasm/gfx_scene.nim"
cp "$ROOT/wasm/gfx_scene.html" "$OUT/gfx/index.html"
cp "$ROOT/wasm/gfx_scene.js"   "$OUT/gfx/gfx_scene.js"
cp "$ROOT/wasm/gfx_scene.wasm" "$OUT/gfx/gfx_scene.wasm"

echo '== building osk_test =='
nim c -f --os:standalone --cpu:wasm32 -d:emscripten --threads:off \
  -o:"$ROOT/wasm/osk_test.js" "$ROOT/wasm/osk_test.nim"
cp "$ROOT/wasm/osk_test.html" "$OUT/osktest/index.html"
cp "$ROOT/wasm/osk_test.js"   "$OUT/osktest/osk_test.js"
cp "$ROOT/wasm/osk_test.wasm" "$OUT/osktest/osk_test.wasm"

echo '== building rememe (sibling repo) =='
( cd "$REME" && ./wasm/build.sh )
cp "$REME/wasm/index.html" "$OUT/rememe/index.html"
cp "$REME/wasm/rememe.js"   "$OUT/rememe/rememe.js"
cp "$REME/wasm/rememe.wasm" "$OUT/rememe/rememe.wasm"

cat > "$OUT/index.html" <<'HTML'
<!DOCTYPE html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>arkenidar — WASM demos</title>
<style>body{font-family:system-ui,sans-serif;background:#0d1117;color:#e6edf3;max-width:40em;margin:2em auto;padding:0 1em}a{color:#79c0ff}</style>
</head><body>
<h1>WASM demos</h1>
<p>Rendered by <a href="https://github.com/arkenidar/nim-gfx">nim-gfx</a> — SDL2 + Cairo + HarfBuzz + FreeType compiled to WASM.</p>
<ul>
  <li><a href="gfx/">gfx — shapes + text demo</a></li>
  <li><a href="rememe/">rememe — memory game</a></li>
  <li><a href="rememe-duo/">rememe-duo — two-screen memory duel</a></li>
  <li><a href="osktest/">osk test — on-screen keyboard / viewport diagnostics</a></li>
</ul>
</body></html>
HTML

echo 'deploy tree:'
find "$OUT" -type f | sed "s#$ROOT/##"
