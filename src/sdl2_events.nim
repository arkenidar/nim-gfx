# sdl2_events.nim — shared SDL2 -> gfx facade input translation.
#
# This file is `include`d by the SDL2 backend (gfx_cairo_sdl2.nim),
# so the facade types (Event, Key, Button) and the `std/options` import are
# already in scope.

import ./sdl2

when defined(emscripten):
  import std/os
  # ---- shared canvas shell (prepended to the app's .js via --pre-js) --------
  # nim-gfx owns the viewport→canvas mapping (fit-to-visual-viewport + OSK
  # handling), so apps don't carry any viewport JS of their own.
  const shellJsPath = currentSourcePath().parentDir.parentDir / "wasm" / "shell.js"
  {.passL: "--pre-js=" & shellJsPath.}

when defined(emscripten):
  # ---- mobile on-screen keyboard bridge (WASM) ------------------------------
  # Emscripten's SDL2 has no SDL_StartTextInput/SDL_StopTextInput, so we own a
  # hidden <input> and expose a generic text-input-region API. The app declares
  # its text-field rects via setTextInputRegions(); on touch we hit-test those
  # rects synchronously (inside the gesture) and focus/blur the input, and the
  # typed text is forwarded back through pollEvent() as evTextInput.
  {.passL: "-sEXPORTED_FUNCTIONS=_main,_nim_gfx_js_input_text,_nim_gfx_hit_text_region,_malloc,_free".}

  var
    gTextRegions: seq[(float, float, float, float)] = @[]
    gTextQueue: seq[string] = @[]

  proc nim_gfx_js_input_text(text: cstring) {.exportc.} =
    if text != nil and text.len > 0:
      gTextQueue.add($text)

  proc nim_gfx_hit_text_region(x, y: cdouble): cint {.exportc.} =
    for (rx, ry, rw, rh) in gTextRegions:
      if x >= rx and x <= rx + rw and y >= ry and y <= ry + rh:
        return 1
    return 0

  {.emit: """
    #include <emscripten.h>
    EM_JS(void, nim_gfx_init_keyboard, (), {
      var canvas = Module.canvas || document.querySelector('canvas');
      if (!canvas || document.getElementById('keyboard-input')) return;
      var input = document.createElement('input');
      input.id = 'keyboard-input';
      input.type = 'text';
      input.setAttribute('autocomplete', 'off');
      input.setAttribute('autocorrect', 'off');
      input.setAttribute('autocapitalize', 'off');
      input.setAttribute('spellcheck', 'false');
      input.setAttribute('aria-hidden', 'true');
      // Keep the input in-viewport (1px, invisible, non-interactive): some
      // Android browsers/IMEs do not deliver `input` events to an element
      // positioned off-screen (left:-9999px). opacity:0 + pointer-events:none
      // keep it visually hidden and never intercepting taps.
      input.style.position = 'fixed';
      input.style.left = '0px';
      input.style.top = '0px';
      input.style.width = '1px';
      input.style.height = '1px';
      input.style.opacity = '0';
      input.style.pointerEvents = 'none';
      input.style.fontSize = '16px';
      document.body.appendChild(input);

      canvas.addEventListener('touchstart', function(e) {
        var t = e.touches[0];
        if (!t) return;
        var rect = canvas.getBoundingClientRect();
        var x = (t.clientX - rect.left) * (canvas.width / rect.width);
        var y = (t.clientY - rect.top) * (canvas.height / rect.height);
        if (Module._nim_gfx_hit_text_region(x, y)) {
          input.focus({preventScroll: true});
        } else {
          input.blur();
        }
      }, {passive: true});

      input.addEventListener('input', function() {
        var text = input.value;
        if (text.length > 0) {
          input.value = '';
          try {
            var bytes = new TextEncoder().encode(text);
            var p = _malloc(bytes.length + 1);
            HEAPU8.set(bytes, p);
            HEAPU8[p + bytes.length] = 0;
            Module._nim_gfx_js_input_text(p);
            _free(p);
          } catch (err) {
            console.error('nim-gfx text forward failed:', err);
          }
        }
      });
    });
    EM_JS(void, nim_gfx_focus_keyboard, (), {
      var el = document.getElementById('keyboard-input');
      if (el) el.focus({preventScroll: true});
    });
    EM_JS(void, nim_gfx_blur_keyboard, (), {
      var el = document.getElementById('keyboard-input');
      if (el) el.blur();
    });
  """.}

  proc nim_gfx_init_keyboard() {.importc: "nim_gfx_init_keyboard", cdecl.}
  proc nim_gfx_focus_keyboard() {.importc: "nim_gfx_focus_keyboard", cdecl.}
  proc nim_gfx_blur_keyboard() {.importc: "nim_gfx_blur_keyboard", cdecl.}

proc toKey(raw: uint32): Key =
  case raw
  of SDLK_BACKSPACE: return keyBackspace
  of SDLK_TAB:       return keyTab
  of SDLK_RETURN:    return keyEnter
  of SDLK_ESCAPE:    return keyEscape
  of SDLK_SPACE:     return keySpace
  of SDLK_DELETE:    return keyDelete
  of SDLK_LEFT:      return keyLeft
  of SDLK_RIGHT:     return keyRight
  of SDLK_UP:        return keyUp
  of SDLK_DOWN:      return keyDown
  of SDLK_HOME:      return keyHome
  of SDLK_END:       return keyEnd
  else:              discard
  if raw >= 0x61'u32 and raw <= 0x7a'u32:
    return Key(ord(keyA) + int(raw - 0x61'u32))
  if raw >= 0x30'u32 and raw <= 0x39'u32:
    return Key(ord(key0) + int(raw - 0x30'u32))
  return keyNone

proc toButton(b: uint8): Button =
  case b
  of SDL_BUTTON_LEFT:   return btnLeft
  of SDL_BUTTON_MIDDLE: return btnMiddle
  of SDL_BUTTON_RIGHT:  return btnRight
  else:                 return btnNone

proc pollEvent*(): Option[Event] =
  when defined(emscripten):
    if gTextQueue.len > 0:
      let t = gTextQueue[0]
      gTextQueue.delete(0)
      return some(Event(kind: evTextInput, text: t))
  while true:
    var e: SDL_Event
    if SDL_PollEvent(addr e) == 0:
      return none(Event)
    case e.typeVal
    of SDL_EVENT_QUIT:
      return some(Event(kind: evQuit))
    of SDL_EVENT_WINDOW:
      if e.window.event == SDL_WINDOWEVENT_CLOSE:
        return some(Event(kind: evQuit))
      if e.window.event == SDL_WINDOWEVENT_RESIZED:
        gWinW = int(e.window.data1); gWinH = int(e.window.data2)
        return some(Event(kind: evResize, resizeW: gWinW, resizeH: gWinH))
    of SDL_EVENT_KEY_DOWN:
      return some(Event(kind: evKeyDown, key: toKey(uint32(e.key.keysym.sym))))
    of SDL_EVENT_KEY_UP:
      return some(Event(kind: evKeyUp, key: toKey(uint32(e.key.keysym.sym))))
    of SDL_EVENT_TEXT_INPUT:
      var text = ""
      for i in 0 ..< SDL_TEXTINPUTEVENT_TEXT_SIZE:
        let ch = e.text.text[i]
        if ch == '\0': break
        text.add(ch)
      return some(Event(kind: evTextInput, text: text))
    of SDL_EVENT_MOUSE_MOTION:
      let (lx, ly) = toLogical(float(e.motion.x), float(e.motion.y))
      return some(Event(kind: evMouseMotion, mouseX: int(lx), mouseY: int(ly)))
    of SDL_EVENT_MOUSE_BUTTON_DOWN:
      let (lx, ly) = toLogical(float(e.button.x), float(e.button.y))
      return some(Event(kind: evMouseDown, button: toButton(e.button.button),
        mouseX: int(lx), mouseY: int(ly)))
    of SDL_EVENT_MOUSE_BUTTON_UP:
      let (lx, ly) = toLogical(float(e.button.x), float(e.button.y))
      return some(Event(kind: evMouseUp, button: toButton(e.button.button),
        mouseX: int(lx), mouseY: int(ly)))
    of SDL_EVENT_MOUSE_WHEEL:
      return some(Event(kind: evMouseWheel,
        wheelX: int(e.wheel.x), wheelY: int(e.wheel.y),
        mouseX: int(e.wheel.mouseX), mouseY: int(e.wheel.mouseY)))
    of SDL_EVENT_FINGER_DOWN:
      let fx = if gWinW > 0: float(e.finger.x) * float(gWinW) else: float(e.finger.x)
      let fy = if gWinH > 0: float(e.finger.y) * float(gWinH) else: float(e.finger.y)
      let (lx, ly) = toLogical(fx, fy)
      return some(Event(kind: evFingerDown, fingerId: e.finger.fingerId,
        fingerX: lx, fingerY: ly,
        fingerDx: float(e.finger.dx), fingerDy: float(e.finger.dy),
        pressure: float(e.finger.pressure)))
    of SDL_EVENT_FINGER_UP:
      let fx = if gWinW > 0: float(e.finger.x) * float(gWinW) else: float(e.finger.x)
      let fy = if gWinH > 0: float(e.finger.y) * float(gWinH) else: float(e.finger.y)
      let (lx, ly) = toLogical(fx, fy)
      return some(Event(kind: evFingerUp, fingerId: e.finger.fingerId,
        fingerX: lx, fingerY: ly,
        fingerDx: float(e.finger.dx), fingerDy: float(e.finger.dy),
        pressure: float(e.finger.pressure)))
    of SDL_EVENT_FINGER_MOTION:
      let fx = if gWinW > 0: float(e.finger.x) * float(gWinW) else: float(e.finger.x)
      let fy = if gWinH > 0: float(e.finger.y) * float(gWinH) else: float(e.finger.y)
      let (lx, ly) = toLogical(fx, fy)
      return some(Event(kind: evFingerMotion, fingerId: e.finger.fingerId,
        fingerX: lx, fingerY: ly,
        fingerDx: float(e.finger.dx), fingerDy: float(e.finger.dy),
        pressure: float(e.finger.pressure)))
    else:
      discard  # uninteresting event; keep draining
