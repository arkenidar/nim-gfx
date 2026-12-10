// nim-gfx WASM canvas shell — shared by every nim-gfx WASM app.
//
// This is prepended (via Emscripten --pre-js) to each app's generated .js, so
// apps do NOT need their own canvas/viewport JS. It:
//   * wires Module.canvas to the page's <canvas>,
//   * keeps the canvas sized to the *safe area* (the screen minus the on-screen
//     keyboard), so opening the keyboard re-flows the layout instead of covering
//     the bottom of the page,
//   * re-runs on keyboard geometry / resize / orientation / visualViewport changes.
//
// The on-screen keyboard height is read from the VirtualKeyboard API where
// available (Chrome/Edge Android): we opt into `overlaysContent` so the browser
// never resizes or scrolls for us, then subtract `boundingRect.height` from
// `innerHeight`. Browsers without VirtualKeyboard fall back to the *visual*
// viewport (Android Chrome resizes it; iOS Safari does not — see README).

var Module = (typeof Module !== 'undefined') ? Module : {};
if (!Module.canvas) Module.canvas = document.querySelector('canvas');

var c = Module.canvas;
var fitting = false;

// Prefer the VirtualKeyboard API: it reports the keyboard's exact on-screen
// rectangle, so we can compute the safe area without depending on
// visualViewport / interactive-widget behavior (which is inconsistent across
// Android browsers).
var usingVk = false;
try {
  if (typeof navigator !== 'undefined' && navigator.virtualKeyboard &&
      'overlaysContent' in navigator.virtualKeyboard) {
    navigator.virtualKeyboard.overlaysContent = true; // take full control
    usingVk = true;
    navigator.virtualKeyboard.addEventListener('geometrychange', nimGfxFit);
  }
} catch (e) {
  usingVk = false;
}

function visibleHeight() {
  if (usingVk) {
    var kh = (navigator.virtualKeyboard && navigator.virtualKeyboard.boundingRect)
             ? navigator.virtualKeyboard.boundingRect.height : 0;
    return window.innerHeight - kh;
  }
  var vv = window.visualViewport;
  return vv ? vv.height : window.innerHeight;
}

// A bottom credit bar (e.g. app "ingredients" with links) overlays the canvas
// bottom; reserve its space so it doesn't cover bottom-docked widgets. Apps opt
// in by giving the bar id="gfx-credit". Defaults to 0 when absent.
function creditHeight() {
  var el = document.getElementById('gfx-credit');
  return el ? el.offsetHeight : 0;
}

function keyboardHeight() {
  if (usingVk && navigator.virtualKeyboard && navigator.virtualKeyboard.boundingRect) {
    return navigator.virtualKeyboard.boundingRect.height;
  }
  return 0;
}

function nimGfxFit() {
  if (fitting) return;
  fitting = true;
  var vv = window.visualViewport;
  var w = vv ? vv.width : window.innerWidth;
  var h = visibleHeight();
  // Reserve space for the credit bar unless the OSK is covering it (with
  // overlaysContent the bar sits behind the keyboard, so don't double-subtract).
  if (keyboardHeight() <= 0) {
    h -= creditHeight();
  }
  c.style.width = w + 'px';
  c.style.height = h + 'px';
  // Let SDL re-read the canvas CSS size and re-flow the layout (its resize
  // handler reads the CSS size and updates the framebuffer).
  window.dispatchEvent(new Event('resize'));
  fitting = false;
}

window.addEventListener('resize', nimGfxFit);
window.addEventListener('orientationchange', nimGfxFit);
if (window.visualViewport) {
  window.visualViewport.addEventListener('resize', nimGfxFit);
}
nimGfxFit();
