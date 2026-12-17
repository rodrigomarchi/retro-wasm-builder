/*
 * RetroHexChat Arcade touch pad.
 *
 * Injected into every game's index.html by `mix arcade.touch_pad` (see
 * lib/mix/tasks/arcade/touch_pad.ex). The engines are untouched: on a touch
 * device this script lays the game picture out to fill the screen and draws an
 * on-screen pad whose buttons dispatch real KeyboardEvents — the same events a
 * physical keyboard produces, which Emscripten's SDL2 reads from `window`.
 *
 * On a desktop with a mouse there is no pad: it is only built when the
 * primary pointer is coarse, or on the first real touch. A desktop only gets
 * the picture fitted to its window, for the engines whose canvas keeps a
 * fixed size (`fitsDesktop`).
 *
 * The <script> tag carries `data-profile`, one of the PROFILES below.
 *
 * The picture is the engine's `#canvas`, laid out over the whole window,
 * unless a profile names another (`picture`) and the element whose box the
 * picture and pad share (`area`): a PC page keeps its own bars around them.
 */
(function () {
  "use strict";

  var script = document.currentScript;
  var profileName = (script && script.getAttribute("data-profile")) || "";

  // [key, code, keyCode, location]
  var KEYS = {
    up: ["ArrowUp", "ArrowUp", 38, 0],
    down: ["ArrowDown", "ArrowDown", 40, 0],
    left: ["ArrowLeft", "ArrowLeft", 37, 0],
    right: ["ArrowRight", "ArrowRight", 39, 0],
    ctrl: ["Control", "ControlLeft", 17, 1],
    alt: ["Alt", "AltLeft", 18, 1],
    shift: ["Shift", "ShiftLeft", 16, 1],
    space: [" ", "Space", 32, 0],
    enter: ["Enter", "Enter", 13, 0],
    esc: ["Escape", "Escape", 27, 0],
    tab: ["Tab", "Tab", 9, 0],
    y: ["y", "KeyY", 89, 0],
    n: ["n", "KeyN", 78, 0],
    w: ["w", "KeyW", 87, 0],
    a: ["a", "KeyA", 65, 0],
    s: ["s", "KeyS", 83, 0],
    d: ["d", "KeyD", 68, 0],
    f5: ["F5", "F5", 116, 0],
    z: ["z", "KeyZ", 90, 0],
    x: ["x", "KeyX", 88, 0],
    slash: ["/", "Slash", 191, 0],
    period: [".", "Period", 190, 0],
    // EstyJS's own code for the Atari ST's right Shift (a browser sends 16).
    shiftRight: ["Shift", "ShiftRight", 901, 2],
    // The Atari ST's Undo key, which EstyJS reads from Page Up.
    undo: ["PageUp", "PageUp", 33, 0],
    backspace: ["Backspace", "Backspace", 8, 0]
  };

  // A button: [label, keys (pressed together, in order), style].
  // style: "hold" (default) = down while touched; "toggle" = latches on/off.
  var FPS_MOVE = { up: ["up"], down: ["down"], left: ["left"], right: ["right"] };

  var PROFILES = {
    // Dwasm's m_misc.c defaults: W/S walk, Left/Right turn, A/D strafe,
    // Ctrl fire, Space use, Shift run; menus move with Up/Down. So the pad's
    // up/down press both (an arrow is unbound in game, a letter in menus).
    doom: {
      aspect: "canvas",
      fitsDesktop: true,
      dpad: { up: ["up", "w"], down: ["down", "s"], left: ["left"], right: ["right"] },
      actions: [
        ["Fire", ["ctrl"], "big"],
        ["Use", ["space"]],
        ["\u25C0 Step", ["a"]],
        ["Step \u25B6", ["d"]],
        ["Run", ["shift"], "toggle"]
      ],
      system: [["Esc", ["esc"]], ["Enter", ["enter"]], ["Map", ["tab"]], ["Y", ["y"]]]
    },
    // ECWolf defaults: arrows, Ctrl fire, Space open, Alt strafe, Shift run.
    wolf3d: {
      aspect: "canvas",
      fitsDesktop: true,
      dpad: FPS_MOVE,
      actions: [
        ["Fire", ["ctrl"], "big"],
        ["Open", ["space"]],
        ["Strafe", ["alt"]],
        ["Run", ["shift"], "toggle"]
      ],
      system: [["Esc", ["esc"]], ["Enter", ["enter"]], ["Y", ["y"]]]
    },
    // Quake shareware on Qwasm (its id1/wasm.cfg) and LibreQuake on FTEQW
    // (the page's id1/rhc_web.cfg): arrows move/turn, CTRL +attack, ALT
    // +strafe, running by default with SHIFT walking. SPACE +jump from each
    // game's default.cfg.
    quake: {
      aspect: "canvas",
      dpad: FPS_MOVE,
      actions: [
        ["Fire", ["ctrl"], "big"],
        ["Jump", ["space"]],
        ["Strafe", ["alt"]],
        ["Walk", ["shift"], "toggle"]
      ],
      system: [["Esc", ["esc"]], ["Enter", ["enter"]], ["Y", ["y"]]]
    },
    // Yamagi Quake II baseq2 default.cfg: arrows, CTRL +attack, SPACE +moveup.
    quake2: {
      aspect: "canvas",
      fitsDesktop: true,
      dpad: FPS_MOVE,
      actions: [
        ["Fire", ["ctrl"], "big"],
        ["Jump", ["space"]],
        ["Strafe", ["alt"]],
        ["Run", ["shift"], "toggle"]
      ],
      system: [["Esc", ["esc"]], ["Enter", ["enter"]], ["Y", ["y"]]]
    },
    // Half-Life default.cfg (the page's autoexec.cfg runs it; Xash3D's own
    // fallback binds have CTRL firing and no +use/+duck key): arrows,
    // ENTER +attack, TAB +use, SPACE +jump, CTRL +duck, ALT +strafe, and
    // SHIFT +speed, which in Half-Life walks (the menu calls it "Walk").
    // The engine sizes its canvas to the CSS box.
    halflife: {
      aspect: 4 / 3,
      resizes: true,
      dpad: FPS_MOVE,
      actions: [
        ["Fire", ["enter"], "big"],
        ["Use", ["tab"]],
        ["Jump", ["space"]],
        ["Duck", ["ctrl"]]
      ],
      system: [["Esc", ["esc"]], ["Strafe", ["alt"]], ["Walk", ["shift"], "toggle"]]
    },
    // Point-and-click: taps on the picture are left clicks already. Action
    // turns the next tap into a right click (use, or a verb menu, depending on
    // the game). Esc skips cut-scenes, Ctrl+F5 opens ScummVM's global menu.
    scummvm: {
      aspect: "canvas",
      singleKeyListener: true,
      dpad: null,
      actions: [],
      // No answers the quit prompts a tap cannot: Drascula's "press Esc again
      // to exit" (any key cancels it) and Lure's "Quit (y/n)?". No other
      // game here gives N a meaning. Keys opens the phone's own keyboard,
      // for what a game asks to be typed: Dreamweb's computers, save names.
      system: [
        ["Esc", ["esc"]],
        ["No", ["n"]],
        ["Menu", ["ctrl", "f5"]],
        ["Action", [], "rightclick"],
        ["Keys", [], "keyboard"]
      ],
      // One page runs every ScummVM game, named last in its fragment
      // ("#-p /data/games/lure/ lure"); a game can add its own buttons.
      // Lure's verb menus move to an item with the pointer while no button
      // is down, which a finger cannot do; its Up and Down move them too, and
      // a tap on the picture then picks the item lit.
      forGame: {
        lure: { actions: [["▲", ["up"]], ["▼", ["down"]]] }
      }
    },
    // The Atari ST PC (EstyJS): its games read the arrows (EstyJS also
    // turns them into the joystick) and Space or the joystick's fire; Esc
    // and Enter answer their menus, and Keys opens the phone's keyboard for
    // what a title screen asks to be typed (CORE's 1, 2, 3, the M for
    // music). A tap on the picture is the ST's mouse, as EstyJS reads it.
    // The page keeps its own bars (the Disk list): the picture and the pad
    // share its stage.
    atarist: {
      aspect: "canvas",
      picture: "EstyJsOutput",
      area: "stage",
      pictureMouse: true,
      dpad: FPS_MOVE,
      actions: [["Fire", ["space"], "big"]],
      system: [["Esc", ["esc"]], ["Enter", ["enter"]], ["Keys", [], "keyboard"]],
      // The page's floppy (`?disk=`) names the program; a program played
      // with other keys gets its own buttons. Rayoïd: Z and X turn, the
      // right Shift fires, / is the motor, Space the hyperspace; its menus
      // walk with the arrows, Return and Undo.
      gameParam: "disk",
      forGame: {
        rayoid: {
          actions: [
            ["Fire", ["shiftRight"], "big"],
            ["Motor", ["slash"]],
            ["\u25C0 Turn", ["z"]],
            ["Turn \u25B6", ["x"]]
          ],
          system: [["Esc", ["esc"]], ["Enter", ["enter"]], ["Undo", ["undo"]], ["Hyper", ["space"]]]
        }
      }
    }
  };

  var profile = PROFILES[profileName];
  if (!profile) return;
  var gameExtras = profile.forGame && profile.forGame[gameName()];
  if (gameExtras) {
    var base = profile;
    profile = {};
    Object.keys(base).forEach(function (k) { profile[k] = base[k]; });
    Object.keys(gameExtras).forEach(function (k) { profile[k] = gameExtras[k]; });
  }

  var pictureId = profile.picture || "canvas";

  function picture() {
    var found = document.getElementById(pictureId);
    if (found) found.classList.add("rhc-picture");
    return found;
  }

  // The game a page runs: named by a query parameter (`gameParam`), or last
  // in the fragment (ScummVM's one page for every game).
  function gameName() {
    if (profile.gameParam) {
      return new URLSearchParams(location.search).get(profile.gameParam) || "";
    }
    return fragmentGame();
  }

  function fragmentGame() {
    var words = decodeURIComponent(location.hash.slice(1)).trim().split(/\s+/);
    return words[words.length - 1] || "";
  }

  // ScummVM sets SDL's keyboard up again each time it makes its window (the
  // game's, a dialog's), and each time Emscripten adds another listener on
  // `window`: six by the time a game runs, so every key reached the game six
  // times ("aaaaaa" in a save name, six Esc). On every device, the keyboard
  // listener the engine adds last replaces the ones before it.
  if (profile.singleKeyListener) singleKeyListener();

  function singleKeyListener() {
    var add = window.addEventListener;
    var remove = window.removeEventListener;
    var current = {};
    window.addEventListener = function (type, listener, options) {
      if (type === "keydown" || type === "keyup" || type === "keypress") {
        var before = current[type];
        if (before) remove.call(window, type, before.listener, before.options);
        current[type] = { listener: listener, options: options };
      }
      return add.call(window, type, listener, options);
    };
  }

  // Engines whose canvas keeps a fixed size (DOOM's 1366x768, Wolfenstein's
  // 640x480, Quake II's 1366x768) ran past a laptop's window or sat small in
  // a corner of a large one. On a desktop their picture is scaled to the
  // window, whole and centred; the pad's layout takes over on a touch device.
  // The `fitsDesktop` profiles; the other engines size their canvas themselves.

  var MIN_PRESS_MS = 90;
  var enabled = false;

  function coarsePointer() {
    return !!(window.matchMedia && window.matchMedia("(pointer: coarse)").matches);
  }

  if (coarsePointer()) {
    enable();
  } else {
    if (profile.fitsDesktop) fitDesktop();
    window.addEventListener("touchstart", enable, { capture: true, passive: true, once: true });
  }

  function fitDesktop() {
    var root = document.documentElement;

    function fit() {
      if (enabled) return;
      var shown = picture();
      if (!shown || !(shown.width > 0 && shown.height > 0)) return;
      var vw = window.innerWidth;
      var vh = window.innerHeight;
      var r = shown.width / shown.height;
      var w = vw;
      var h = vh;
      if (w / h > r) w = h * r;
      else h = w / r;
      w = Math.floor(w);
      h = Math.floor(h);
      root.classList.add("rhc-fit");
      root.style.setProperty("--rhc-x", Math.round((vw - w) / 2) + "px");
      root.style.setProperty("--rhc-y", Math.round((vh - h) / 2) + "px");
      root.style.setProperty("--rhc-w", w + "px");
      root.style.setProperty("--rhc-h", h + "px");
    }

    function start() {
      fit();
      window.addEventListener("resize", fit);
      var shown = picture();
      if (shown && window.MutationObserver) {
        new MutationObserver(fit).observe(shown, { attributes: true, attributeFilter: ["width", "height"] });
      }
    }

    if (document.body) start();
    else document.addEventListener("DOMContentLoaded", start);
  }

  function enable() {
    if (enabled) return;
    enabled = true;
    document.documentElement.classList.remove("rhc-fit");
    refusePointerLock();

    if (document.body) build();
    else document.addEventListener("DOMContentLoaded", build);
  }

  // Every engine here locks the pointer to its canvas for mouse look, on a
  // click or (Dwasm) on the first key. A phone has no mouse to lock, and a
  // granted lock sends every later touch to the canvas and makes the pad's
  // setPointerCapture throw: only the first button pressed would ever work.
  // So on a touch device the lock request does nothing; engines read
  // `document.pointerLockElement` and carry on unlocked.
  function refusePointerLock() {
    Element.prototype.requestPointerLock = function () {
      return Promise.resolve();
    };
    if (document.pointerLockElement && document.exitPointerLock) document.exitPointerLock();
  }

  // ---------------------------------------------------------------------
  // Keyboard events
  // ---------------------------------------------------------------------

  var down = {}; // key name -> press count
  var downAt = {};

  function modifiers() {
    return { ctrlKey: !!down.ctrl, altKey: !!down.alt, shiftKey: !!down.shift };
  }

  function dispatch(type, name) {
    var k = KEYS[name];
    var m = modifiers();
    var ev = new KeyboardEvent(type, {
      key: k[0],
      code: k[1],
      location: k[3],
      bubbles: true,
      cancelable: true,
      ctrlKey: m.ctrlKey,
      altKey: m.altKey,
      shiftKey: m.shiftKey
    });
    // Emscripten's SDL2 still reads the legacy fields.
    Object.defineProperty(ev, "keyCode", { get: function () { return k[2]; } });
    Object.defineProperty(ev, "which", { get: function () { return k[2]; } });
    Object.defineProperty(ev, "charCode", { get: function () { return 0; } });
    document.dispatchEvent(ev);
  }

  function press(name) {
    down[name] = (down[name] || 0) + 1;
    if (down[name] === 1) {
      downAt[name] = Date.now();
      dispatch("keydown", name);
    }
  }

  function release(name) {
    if (!down[name]) return;
    // A quick tap must outlast an engine tic, or the game never sees it.
    var wait = MIN_PRESS_MS - (Date.now() - downAt[name]);
    if (wait > 0) {
      setTimeout(function () { release(name); }, wait);
      return;
    }
    down[name] -= 1;
    if (down[name] === 0) dispatch("keyup", name);
  }

  function releaseAll() {
    Object.keys(down).forEach(function (name) {
      if (down[name] > 0) {
        down[name] = 0;
        dispatch("keyup", name);
      }
    });
    var lit = document.querySelectorAll(".rhc-pad .rhc-on");
    for (var i = 0; i < lit.length; i++) lit[i].classList.remove("rhc-on");
  }

  // ---------------------------------------------------------------------
  // Pad
  // ---------------------------------------------------------------------

  var pad, canvas;

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text) e.textContent = text;
    return e;
  }

  function button(spec, cls) {
    var b = el("button", "rhc-btn " + (cls || "") + (spec[2] === "big" ? " rhc-big" : ""), spec[0]);
    b.type = "button";
    b.setAttribute("data-keys", spec[1].join("+"));
    var keys = spec[1];

    if (spec[2] === "keyboard") {
      b.setAttribute("aria-pressed", "false");
      // The phone shows its keyboard only for a focus inside a gesture.
      b.addEventListener("pointerup", function (e) {
        e.preventDefault();
        toggleTyping(b);
      });
      return b;
    }

    if (spec[2] === "rightclick") {
      b.setAttribute("aria-pressed", "false");
      b.addEventListener("pointerdown", function (e) {
        e.preventDefault();
        armRightClick(!rightClickArmed, b);
      });
      return b;
    }

    if (spec[2] === "toggle") {
      var on = false;
      b.addEventListener("pointerdown", function (e) {
        e.preventDefault();
        on = !on;
        b.classList.toggle("rhc-on", on);
        b.setAttribute("aria-pressed", on ? "true" : "false");
        keys.forEach(on ? press : release);
      });
      return b;
    }

    var active = {};
    // The key goes out before the capture: a capture the browser refuses
    // must not swallow the press.
    b.addEventListener("pointerdown", function (e) {
      e.preventDefault();
      active[e.pointerId] = true;
      b.classList.add("rhc-on");
      keys.forEach(press);
      if (b.setPointerCapture) b.setPointerCapture(e.pointerId);
    });
    function up(e) {
      if (!active[e.pointerId]) return;
      delete active[e.pointerId];
      if (Object.keys(active).length === 0) b.classList.remove("rhc-on");
      keys.slice().reverse().forEach(release);
    }
    b.addEventListener("pointerup", up);
    b.addEventListener("pointercancel", up);
    b.addEventListener("lostpointercapture", up);
    return b;
  }

  // ---------------------------------------------------------------------
  // Right click: a phone has no second button, and ScummVM's own
  // two-finger tap never reaches it here. Armed by the pad's Action button,
  // the next tap on the picture is held back from the engine's touch handling
  // and sent as a right mouse click at the same point.
  // ---------------------------------------------------------------------

  var rightClickArmed = false;
  var rightClickButton = null;
  var heldTouch = null;

  function armRightClick(on, b) {
    rightClickArmed = on;
    if (b) rightClickButton = b;
    if (rightClickButton) {
      rightClickButton.classList.toggle("rhc-on", on);
      rightClickButton.setAttribute("aria-pressed", on ? "true" : "false");
    }
  }

  // button: 0 left, 2 right (MouseEvent.button); buttons: those held (1, 2).
  function mouse(type, x, y, button, buttons) {
    var target = canvas || picture();
    if (!target) return;
    target.dispatchEvent(new MouseEvent(type, {
      bubbles: true,
      cancelable: true,
      view: window,
      clientX: x,
      clientY: y,
      screenX: x,
      screenY: y,
      button: button,
      buttons: buttons
    }));
  }

  function onPicture(e) {
    var target = canvas || picture();
    return target && (e.target === target || target.contains(e.target));
  }

  // ---------------------------------------------------------------------
  // Typing: the phone's keyboard, its characters sent on as keys
  // ---------------------------------------------------------------------

  // A field off the picture holds the phone's keyboard open. What is typed
  // in it never reaches the engine as such (a phone's keyboard reports most
  // keys as "Unidentified"): each character goes on as a key with its own
  // code and character, as a desktop keyboard would send it.
  var typing = null;
  var SENTINEL = "  ";

  function keyFor(c) {
    var up = c.toUpperCase();
    if (/^[a-z]$/i.test(c)) return [c, "Key" + up, up.charCodeAt(0), 0];
    if (/^[0-9]$/.test(c)) return [c, "Digit" + c, c.charCodeAt(0), 0];
    if (c === " ") return KEYS.space;
    if (c === "-") return ["-", "Minus", 189, 0];
    if (c === ".") return [".", "Period", 190, 0];
    return null;
  }

  function keyEvent(type, k, code, charCode) {
    var ev = new KeyboardEvent(type, { key: k[0], code: k[1], bubbles: true, cancelable: true });
    Object.defineProperty(ev, "keyCode", { get: function () { return code; } });
    Object.defineProperty(ev, "which", { get: function () { return code; } });
    Object.defineProperty(ev, "charCode", { get: function () { return charCode; } });
    document.dispatchEvent(ev);
  }

  // One key at a time, each held a moment: a key let go in the same frame
  // it went down reads as held to the engine, which repeats it.
  var typed = [];
  var typingBusy = false;

  function sendKey(k, charCode) {
    typed.push([k, charCode]);
    if (!typingBusy) nextKey();
  }

  function nextKey() {
    var item = typed.shift();
    if (!item) { typingBusy = false; return; }
    typingBusy = true;
    var k = item[0];
    keyEvent("keydown", k, k[2], 0);
    if (item[1]) keyEvent("keypress", k, item[1], item[1]);
    setTimeout(function () {
      keyEvent("keyup", k, k[2], 0);
      setTimeout(nextKey, MIN_PRESS_MS / 2);
    }, MIN_PRESS_MS);
  }

  function typeText(text) {
    for (var i = 0; i < text.length; i++) {
      var k = keyFor(text[i]);
      if (k) sendKey(k, text.charCodeAt(i));
    }
  }

  function typingField() {
    if (typing) return typing;
    typing = document.createElement("input");
    typing.className = "rhc-typing";
    typing.setAttribute("aria-label", "Type into the game");
    ["autocomplete", "autocorrect", "autocapitalize"].forEach(function (a) { typing.setAttribute(a, "off"); });
    typing.spellcheck = false;
    typing.value = SENTINEL;
    // Its own keys stop here: the engine hears only the ones sent on.
    ["keydown", "keypress", "keyup"].forEach(function (type) {
      typing.addEventListener(type, function (e) {
        e.stopPropagation();
        if (type !== "keydown") return;
        if (e.key === "Enter") { e.preventDefault(); sendKey(KEYS.enter, 13); }
        else if (e.key === "Backspace" && typing.value.length >= SENTINEL.length) {
          e.preventDefault();
          sendKey(KEYS.backspace, 0);
        }
      });
    });
    typing.addEventListener("input", function (e) {
      if (e.inputType && e.inputType.indexOf("delete") === 0) sendKey(KEYS.backspace, 0);
      else if (e.data) typeText(e.data);
      typing.value = SENTINEL;
    });
    document.body.appendChild(typing);
    return typing;
  }

  function toggleTyping(b) {
    var field = typingField();
    var on = document.activeElement !== field;
    if (on) field.focus();
    else field.blur();
    b.classList.toggle("rhc-on", on);
    b.setAttribute("aria-pressed", on ? "true" : "false");
    field.onblur = function () {
      b.classList.remove("rhc-on");
      b.setAttribute("aria-pressed", "false");
    };
  }

  // A touch on the picture is the mouse itself: the button goes down where the
  // finger lands, the pointer follows it, and the button comes up when it
  // lifts, held at least LEFT_PRESS_MS. ScummVM's own tap is a click with no
  // length, which an engine that reads whether the button is down (Drascula's
  // walk) never sees. With Action armed, the touch is a right click instead,
  // where the finger lifts.
  var LEFT_PRESS_MS = 150;
  // An engine whose pointer follows the mouse a frame or two behind (the
  // Atari ST's) would take the press where the pointer was before the
  // finger landed: the button goes down this long after the move.
  var pressLead = profile.pictureMouse ? 200 : 0;
  // Such an engine sees a press of 40 ms; a longer one pushes a double tap's
  // two clicks past GEM's double-click time.
  var leftPress = profile.pictureMouse ? 60 : LEFT_PRESS_MS;

  function pictureTouches() {
    function touchOf(e) {
      for (var i = 0; i < e.changedTouches.length; i++) {
        if (e.changedTouches[i].identifier === heldTouch.id) return e.changedTouches[i];
      }
      return null;
    }
    window.addEventListener("touchstart", function (e) {
      if (!onPicture(e)) return;
      e.preventDefault();
      e.stopImmediatePropagation();
      if (heldTouch) return;
      var t = e.changedTouches[0];
      heldTouch = {
        id: t.identifier, x: t.clientX, y: t.clientY,
        right: rightClickArmed, since: Date.now()
      };
      if (heldTouch.right) return;
      mouse("mousemove", t.clientX, t.clientY, 0, 0);
      var x = t.clientX, y = t.clientY;
      if (pressLead) setTimeout(function () { mouse("mousedown", x, y, 0, 1); }, pressLead);
      else mouse("mousedown", x, y, 0, 1);
    }, { capture: true, passive: false });
    window.addEventListener("touchmove", function (e) {
      if (!heldTouch) return;
      e.preventDefault();
      e.stopImmediatePropagation();
      var t = touchOf(e);
      if (!t) return;
      heldTouch.x = t.clientX;
      heldTouch.y = t.clientY;
      if (!heldTouch.right) mouse("mousemove", t.clientX, t.clientY, 0, 1);
    }, { capture: true, passive: false });
    function end(e) {
      if (!heldTouch || !touchOf(e)) return;
      e.preventDefault();
      e.stopImmediatePropagation();
      var at = heldTouch;
      heldTouch = null;
      if (at.right) {
        armRightClick(false);
        if (e.type === "touchcancel") return;
        mouse("mousemove", at.x, at.y, 0, 0);
        mouse("mousedown", at.x, at.y, 2, 2);
        setTimeout(function () { mouse("mouseup", at.x, at.y, 2, 0); }, MIN_PRESS_MS);
        return;
      }
      var wait = Math.max(0, pressLead + leftPress - (Date.now() - at.since));
      setTimeout(function () { mouse("mouseup", at.x, at.y, 0, 0); }, wait);
    }
    window.addEventListener("touchend", end, { capture: true, passive: false });
    window.addEventListener("touchcancel", end, { capture: true, passive: false });
  }

  function dpad(map) {
    var d = el("div", "rhc-dpad");
    d.setAttribute("role", "group");
    d.setAttribute("aria-label", "Direction pad");
    var arrows = { up: "▲", down: "▼", left: "◀", right: "▶" };
    Object.keys(arrows).forEach(function (dir) {
      d.appendChild(el("span", "rhc-arrow rhc-" + dir, arrows[dir]));
    });
    d.appendChild(el("span", "rhc-hub"));

    var current = []; // directions held
    var pointer = null;

    function directions(e) {
      var r = d.getBoundingClientRect();
      var dx = e.clientX - (r.left + r.width / 2);
      var dy = e.clientY - (r.top + r.height / 2);
      var dead = r.width * 0.12;
      if (dx * dx + dy * dy < dead * dead) return [];
      // 8 sectors: a diagonal holds two directions (walk + turn).
      var a = Math.atan2(dy, dx) * 180 / Math.PI; // 0 = right, 90 = down
      var out = [];
      if (a > -67.5 && a < 67.5) out.push("right");
      if (a > 22.5 && a < 157.5) out.push("down");
      if (a > 112.5 || a < -112.5) out.push("left");
      if (a > -157.5 && a < -22.5) out.push("up");
      return out;
    }

    function set(dirs) {
      current.forEach(function (dir) {
        if (dirs.indexOf(dir) < 0) {
          map[dir].slice().reverse().forEach(release);
          d.classList.remove("rhc-" + dir + "-on");
        }
      });
      dirs.forEach(function (dir) {
        if (current.indexOf(dir) < 0) {
          map[dir].forEach(press);
          d.classList.add("rhc-" + dir + "-on");
        }
      });
      current = dirs;
    }

    d.addEventListener("pointerdown", function (e) {
      e.preventDefault();
      if (pointer !== null) return;
      pointer = e.pointerId;
      set(directions(e));
      if (d.setPointerCapture) d.setPointerCapture(e.pointerId);
    });
    d.addEventListener("pointermove", function (e) {
      if (e.pointerId === pointer) set(directions(e));
    });
    function end(e) {
      if (e.pointerId !== pointer) return;
      pointer = null;
      set([]);
    }
    d.addEventListener("pointerup", end);
    d.addEventListener("pointercancel", end);
    d.addEventListener("lostpointercapture", end);
    return d;
  }

  function build() {
    canvas = picture();
    document.documentElement.classList.add("rhc-touch");

    pad = el("div", "rhc-pad");
    pad.setAttribute("data-profile", profileName);
    if (profile.dpad) pad.appendChild(dpad(profile.dpad));

    if (profile.actions.length) {
      var actions = el("div", "rhc-actions");
      profile.actions.forEach(function (spec) { actions.appendChild(button(spec)); });
      pad.appendChild(actions);
    }

    var system = el("div", "rhc-system");
    profile.system.forEach(function (spec) { system.appendChild(button(spec, "rhc-small")); });
    pad.appendChild(system);

    // No long-press menu, no double-tap zoom, no compatibility mouse events
    // reaching the engine's document-level mouse listeners.
    pad.addEventListener("touchstart", function (e) { e.preventDefault(); }, { passive: false });
    pad.addEventListener("contextmenu", function (e) { e.preventDefault(); });
    document.addEventListener("gesturestart", function (e) { e.preventDefault(); });
    document.body.appendChild(pad);
    // A finger on the picture holds the mouse's button (pictureTouches): the
    // point-and-click games, and the Atari ST, whose mouse misses a tap's
    // instant press and release.
    if (profile.pictureMouse || profile.system.some(function (spec) { return spec[2] === "rightclick"; })) pictureTouches();

    window.addEventListener("blur", releaseAll);
    document.addEventListener("visibilitychange", function () {
      if (document.hidden) releaseAll();
    });

    window.addEventListener("resize", scheduleLayout);
    window.addEventListener("orientationchange", scheduleLayout);
    if (window.visualViewport) window.visualViewport.addEventListener("resize", scheduleLayout);
    if (canvas && window.MutationObserver) {
      new MutationObserver(scheduleLayout).observe(canvas, { attributes: true, attributeFilter: ["width", "height"] });
    }
    layout();
  }

  // ---------------------------------------------------------------------
  // Layout: the picture as large as the screen allows, the pad around it
  // ---------------------------------------------------------------------

  var pending = false;
  var lastBox = "";

  function scheduleLayout(e) {
    if (e && e.rhcSynthetic) return;
    if (pending) return;
    pending = true;
    requestAnimationFrame(function () {
      pending = false;
      layout();
    });
  }

  function aspect() {
    if (typeof profile.aspect === "number") return profile.aspect;
    if (profile.aspect === "canvas" && canvas && canvas.width > 0 && canvas.height > 0) {
      return canvas.width / canvas.height;
    }
    return null; // fill
  }

  function layout() {
    var vw = window.innerWidth;
    var vh = window.innerHeight;
    var portrait = vh >= vw;
    // The box the picture and pad share: the window, or the profile's area.
    var shared = profile.area && document.getElementById(profile.area);
    var box0 = shared ? shared.getBoundingClientRect() : { left: 0, top: 0, width: vw, height: vh };
    var root = document.documentElement;
    root.classList.toggle("rhc-portrait", portrait);
    root.classList.toggle("rhc-landscape", !portrait);

    // Room the pad needs: below the picture when upright, beside it (the
    // pad may overlap the picture's edges, never its middle) when on its side.
    var area;
    var bw = box0.width;
    var bh = box0.height;
    if (portrait) {
      var reserve = profile.dpad ? Math.min(Math.max(bh * 0.4, 240), 360) : 72;
      area = { x: box0.left, y: box0.top, w: bw, h: Math.max(bh - reserve, bh * 0.35) };
    } else {
      // Each side keeps room for a column of thumb buttons; on wide phones
      // the picture's own height is the limit and this costs nothing.
      var side = profile.dpad ? Math.min(96, bw * 0.15) : 0;
      area = { x: box0.left + side, y: box0.top, w: bw - 2 * side, h: bh };
    }

    var r = aspect();
    var w = area.w;
    var h = area.h;
    if (r) {
      if (w / h > r) w = h * r;
      else h = w / r;
    }
    w = Math.floor(w);
    h = Math.floor(h);
    var x = Math.round(area.x + (area.w - w) / 2);
    var y = Math.round(portrait ? area.y : area.y + (area.h - h) / 2);

    root.style.setProperty("--rhc-x", x + "px");
    root.style.setProperty("--rhc-y", y + "px");
    root.style.setProperty("--rhc-w", w + "px");
    root.style.setProperty("--rhc-h", h + "px");
    root.style.setProperty("--rhc-below", vh - (y + h) + "px");
    // How far the shared box stops short of the window's edges: the pad's
    // buttons keep inside it, clear of a page's own bars.
    root.style.setProperty("--rhc-area-top", Math.round(box0.top) + "px");
    root.style.setProperty("--rhc-area-bottom", Math.round(vh - (box0.top + bh)) + "px");

    var box = [x, y, w, h].join(",");
    if (profile.resizes && box !== lastBox) {
      // Engines that size their framebuffer to the canvas' CSS box (SDL's
      // resizable windows) only re-read it on a window resize.
      var ev = new Event("resize");
      ev.rhcSynthetic = true;
      window.dispatchEvent(ev);
    }
    lastBox = box;
  }
})();
