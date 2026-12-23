defmodule Mix.Tasks.Arcade.Pc.Page do
  @moduledoc """
  The page of a PC on the static host (`priv/pc/index.html.eex`): the
  platform's window around v86's screen — title bar, toolbar (Restart, full
  screen, the touch keyboard, licences, source) and a status bar — shared by
  every system; what differs is said here, per system.

  - **DOS** boots FreeDOS from its disk every time and says it is ready on
    COM1 (`RHC-READY`, written by `FDAUTO.BAT`); Restart reboots it.
  - **ReactOS** opens from a saved state at its desktop (booting it would take
    a minute), so it is ready once the state is restored; Restart loads the
    page again, which restores the same state. It is driven with the mouse,
    which v86 reads relative: a click on the screen locks the pointer to it,
    as v86's own demo does (Esc gives it back), and a button sends
    Ctrl+Alt+Del, which the browser would keep for itself.
  - **RISC OS** is not v86: RPCEmu-WASM, a Risc PC emulator built with Qt
    for WebAssembly, multi-threaded. Its page loads Qt's loader instead of
    v86, and coi-serviceworker first, which gives the page the cross-origin
    isolation shared memory needs on a host that does not send the headers
    (the page reloads itself once, the first time). The folders RPCEmu's
    data packer drops are made again before the program starts; the PC is
    ready once RPCEmu's HostFS registers. Restart loads the page again. On a
    touch screen the page is laid out 800 px wide or more, so the phone shows
    RPCEmu's window whole, and a finger is turned into its three-button
    mouse: a tap clicks, a drag drags, a finger held still opens a menu.
  - **The Atari ST** is EstyJS, an emulator in plain JavaScript booting
    EmuTOS. Each program is a floppy of its own, chosen from a list in the
    toolbar: choosing one loads the page again with it in drive A (`?disk=`),
    a fresh ST that starts it. Sound is off until its button is pressed, as
    EstyJS starts.
  - **KolibriOS** boots its official 1.44 MB floppy every time, as v86's own
    demo profile does (the boot screen waits five seconds, then the desktop
    comes up); it is ready once the screen turns graphical. Restart reboots
    it. The mouse and Ctrl+Alt+Del (which opens its process manager) are
    ReactOS's.
  """

  @template "priv/pc/index.html.eex"

  @keyboard_icon """
  <svg data-icon="ctrl-alt-del" class="icon" viewBox="0 0 16 16" shape-rendering="crispEdges" aria-hidden="true"><rect x="0" y="4" width="16" height="9" fill="#000"/><rect x="1" y="5" width="4" height="7" fill="#fff"/><rect x="6" y="5" width="4" height="7" fill="#fff"/><rect x="11" y="5" width="4" height="7" fill="#fff"/><rect x="2" y="7" width="2" height="1" fill="#000080"/><rect x="7" y="7" width="2" height="1" fill="#000080"/><rect x="12" y="7" width="2" height="1" fill="#e00000"/><rect x="2" y="9" width="2" height="1" fill="#000080"/><rect x="7" y="9" width="2" height="1" fill="#000080"/><rect x="12" y="9" width="2" height="1" fill="#e00000"/></svg>
  """

  # On a touch screen v86 drives the pointer as a laptop's touchpad does.
  @touch_hint "Drag a finger to move the pointer; tap to click"
  # How long a tap holds the PC's mouse button: longer than KolibriOS's poll.
  @tap_hold_ms 120

  @hard_disk_js "    hda: { url: disk.url, size: disk.size, async: true, use_parts: true, fixed_chunk_size: disk.chunk_size },"

  @doc """
  The page of `system` (`:dos`, `:reactos` or `:kolibrios`) for `machine`:
  its disk (`url`, `size` and, for a hard disk in parts, `chunk_size`) and,
  for ReactOS, the saved state's file.
  """
  @spec render(:dos | :reactos | :kolibrios | :riscos | :atarist | :dsl | :pdp11, map()) ::
          String.t()
  def render(system, machine) do
    assigns =
      for {key, value} <- assigns(system, machine),
          do: {key, if(is_binary(value), do: String.trim_trailing(value), else: value)}

    assigns =
      assigns
      |> Keyword.put_new(:engine, :v86)
      |> Keyword.put_new(:tap_keyboard, false)
      |> Keyword.put_new(:touch_hint, nil)
      |> then(&Keyword.put_new(&1, :noun, &1[:name]))
      |> then(&Keyword.put_new(&1, :closing, closing(&1[:noun])))

    EEx.eval_file(@template, assigns: assigns)
  end

  # A machine is switched off; a system, known by its bare name, is shut down.
  defp closing("the " <> _ = machine), do: "switches #{machine} off"
  defp closing(system), do: "shuts #{system} down"

  defp assigns(:dos, %{disk: disk}) do
    [
      # A typed PC: a tap on the screen opens the phone's keyboard. The PCs
      # driven by the mouse leave the tap to the pointer (v86 moves it as a
      # touchpad does and clicks on a tap); their Keyboard button opens it.
      tap_keyboard: true,
      title: "DOS Prompt — FreeDOS in your browser",
      name: "DOS Prompt",
      noun: "the PC",
      badge: "FreeDOS 1.4",
      licence: "freedos",
      powered_by: "FreeDOS",
      hint: "Type <kbd>HELP</kbd>, <kbd>MENU</kbd>, <kbd>GAMES</kbd> or <kbd>GEM</kbd>",
      disk_json: JSON.encode!(disk),
      drive_js: @hard_disk_js,
      machine_js: """
          memory_size: 64 * 1024 * 1024,
          vga_memory_size: 8 * 1024 * 1024,
          acpi: false,
          fastboot: true,
      """,
      ready_js: """
        // Tests and captures wait on this instead of on the clock.
        window.rhcDos = { emulator, ready: new Promise((resolve) => {
          let serial = "";
          emulator.add_listener("serial0-output-byte", (byte) => {
            serial += String.fromCharCode(byte);
            if (serial.includes("RHC-READY")) resolve();
          });
        }) };
      """,
      restart_js: "emulator.restart();",
      extra_buttons: "",
      extra_js: ""
    ]
  end

  defp assigns(:reactos, %{disk: disk, state: state} = machine) do
    [
      title: "ReactOS — a free Windows-compatible system in your browser",
      name: "ReactOS",
      badge: "ReactOS #{machine.version}",
      licence: "reactos",
      powered_by: "ReactOS",
      hint: "Click the screen to use the mouse; <kbd>Esc</kbd> gives it back",
      touch_hint: @touch_hint,
      disk_json: JSON.encode!(disk),
      drive_js: @hard_disk_js,
      machine_js: """
          initial_state: { url: #{JSON.encode!(state)} },
          memory_size: #{machine.memory_mb} * 1024 * 1024,
          vga_memory_size: #{machine.vga_memory_mb} * 1024 * 1024,
          acpi: #{machine.acpi},
          uart1: #{machine.uart1},
      """,
      ready_js: """
        // Tests and captures wait on this instead of on the clock: the PC
        // is ready once its saved state is restored and running.
        window.rhcReactos = { emulator, ready: new Promise((resolve) => {
          emulator.add_listener("emulator-started", () => resolve());
        }) };
      """,
      restart_js: "location.reload();",
      extra_buttons: ctrl_alt_del_button(),
      extra_js: mouse_and_ctrl_alt_del_js()
    ]
  end

  defp assigns(:kolibrios, %{disk: disk} = machine) do
    [
      title: "KolibriOS — a whole desktop system on one floppy, in your browser",
      name: "KolibriOS",
      badge: "KolibriOS #{machine.version}",
      licence: "kolibrios",
      powered_by: "KolibriOS",
      hint: "Click the screen to use the mouse; <kbd>Esc</kbd> gives it back",
      touch_hint: @touch_hint,
      disk_json: JSON.encode!(disk),
      drive_js: "    fda: { url: disk.url, size: disk.size },",
      machine_js: """
          memory_size: #{machine.memory_mb} * 1024 * 1024,
          vga_memory_size: #{machine.vga_memory_mb} * 1024 * 1024,
          acpi: #{machine.acpi},
      """,
      ready_js: """
        // Tests and captures wait on this instead of on the clock: the PC
        // is ready once its screen turns graphical (the desktop's mode).
        window.rhcKolibrios = { emulator, ready: new Promise((resolve) => {
          emulator.add_listener("screen-set-size", ([, , bpp]) => { if (bpp > 0) resolve(); });
        }) };
      """,
      restart_js: "emulator.restart();",
      extra_buttons: ctrl_alt_del_button(),
      extra_js: mouse_and_ctrl_alt_del_js()
    ]
  end

  defp assigns(:dsl, %{disk: disk} = machine) do
    [
      title: "Damn Small Linux — a whole Linux desktop in 50 MB, in your browser",
      name: "Damn Small Linux",
      badge: "DSL #{machine.version}",
      licence: "dsl",
      powered_by: "Damn Small Linux",
      hint:
        "Click the screen to use the mouse; <kbd>Esc</kbd> gives it back. <kbd>Enter</kbd> skips the boot prompt",
      touch_hint: "#{@touch_hint}. The boot prompt goes on by itself",
      disk_json: JSON.encode!(disk),
      drive_js: "    cdrom: { url: disk.url, size: disk.size, async: true },",
      machine_js: """
          memory_size: #{machine.memory_mb} * 1024 * 1024,
          vga_memory_size: #{machine.vga_memory_mb} * 1024 * 1024,
          acpi: #{machine.acpi},
      """,
      ready_js: """
        // Tests and captures wait on this instead of on the clock: the PC
        // is ready once its screen turns graphical (X starts).
        window.rhcDsl = { emulator, ready: new Promise((resolve) => {
          emulator.add_listener("screen-set-size", ([, , bpp]) => { if (bpp > 0) resolve(); });
        }) };
      """,
      restart_js: "emulator.restart();",
      # No Ctrl+Alt+Del button: DSL's inittab gives those keys to
      # "/etc/init 0", which switches the machine off.
      extra_buttons: "",
      extra_js: mouse_lock_js()
    ]
  end

  defp assigns(:riscos, %{empty_dirs: empty_dirs} = machine) do
    [
      engine: :rpcemu,
      title: "RISC OS — the Acorn desktop in your browser",
      name: "RISC OS",
      badge: "RISC OS #{machine.version}",
      licence: "riscos",
      powered_by: "RISC OS",
      hint: "Middle mouse button (the wheel) opens RISC OS's menus",
      touch_hint: "Tap to click, tap twice to open; hold a finger still for a menu",
      engine_head: """
      <script src="coi-serviceworker.js"></script>
      <script src="qtloader.js"></script>
      <style>
        #screen { position: absolute; inset: 0; }
        /* A finger is the page's to read (below), never the browser's to scroll or zoom. */
        #stage { touch-action: none; }
        #keyboard { display: none !important; }
        /* A laptop's short window (a 1366x768 screen leaves ~650 px): RPCEmu's
           window is 624 px tall and Qt only scrolls when it gets less, so the
           page's bars go to a column at the left, where a wide screen has room,
           and the stage takes the whole height. */
        @media (hover: hover) and (max-height: 720px) and (min-width: 1040px) {
          html body { display: grid; grid-template-columns: 230px 1fr; grid-template-rows: auto auto 1fr; }
          html .titlebar { grid-column: 1; grid-row: 1; flex-wrap: wrap; }
          html .toolbar { grid-column: 1; grid-row: 2; flex-direction: column; align-items: stretch; border-bottom: 0; }
          html .toolbar .sep, html .toolbar .grow { display: none; }
          html .statusbar { grid-column: 1; grid-row: 3; flex-direction: column; align-content: flex-start; border-top: 0; }
          html #stage { grid-column: 2; grid-row: 1 / 4; }
          html .statusbar .field--grow { flex: 0 0 auto; }
        }
      </style>
      """,
      engine_script: """
      <script>
        const params = new URLSearchParams(location.search);
        if (params.get("embed") === "1") document.body.classList.add("embed");
        const screen = document.getElementById("screen");
        const status = document.getElementById("status");
        // Folders RPCEmu's data packer drops for being empty (HardDisc4's
        // !Boot looks for some of them).
        const emptyDirs = #{JSON.encode!(empty_dirs)};
        let ready;
        // Tests and captures wait on this instead of on the clock: the PC is
        // ready once RPCEmu's HostFS registers, as RISC OS boots.
        window.rhcRiscos = { ready: new Promise((resolve) => { ready = resolve; }) };

        const stage = document.getElementById("stage");

        // RPCEmu's window is 800x624 (its menu bar over RISC OS's 800x600) and Qt sizes it from
        // the page's own layout. On a touch screen the page is laid out wide enough for it
        // (the viewport's width) and the phone shows it whole, so a finger lands where it
        // touches; scaling the element instead makes Qt shrink its window and add scroll bars.
        const viewport = document.querySelector('meta[name="viewport"]');
        const touchScreen = matchMedia("(hover: none)").matches;
        const fitViewport = () => {
          const w = window.screen.width, h = window.screen.height;
          let width = 800;
          for (let i = 0; i < 3; i++) {
            const chrome = document.body.offsetHeight - stage.offsetHeight;
            width = Math.max(800, Math.ceil(((624 + chrome) * w) / h));
          }
          viewport.setAttribute("content", "width=" + width);
          // Qt draws at the device's pixel ratio times the page's zoom; below 1 its canvas
          // comes out striped (a 360 px screen at 2x shows an 800 px page at 0.9). It is
          // told a ratio that keeps that product at 1 or more.
          const least = width / w;
          const real = window.devicePixelRatio;
          if (real < least)
            Object.defineProperty(window, "devicePixelRatio", { configurable: true, get: () => least });
        };
        if (touchScreen) {
          fitViewport();
          addEventListener("orientationchange", fitViewport);
        }

        // A finger drives RISC OS's three-button mouse: a tap clicks Select (held a moment, as
        // RPCEmu reads its buttons by polling), a drag drags with Select held, and a finger
        // held still opens a menu (the middle button, Menu). The finger's own events never
        // reach the emulator; what it does goes to Qt as the mouse's.
        const HOLD_MS = 500, CLICK_MS = 120, SLOP = 12;
        let touch = null;
        const send = (type, x, y, button, buttons) => {
          // Qt draws inside a shadow root: the event goes to the element under the finger there.
          const target = (screen.shadowRoot || document).elementFromPoint(x, y) || screen;
          const event = new PointerEvent(type, { bubbles: true, cancelable: true, composed: true,
            pointerId: 1, pointerType: "mouse", isPrimary: true, clientX: x, clientY: y, button, buttons });
          // Qt reads where the pointer is on its element (offsetX/Y), which a browser may
          // work out wrongly for an event the page made: it is given here.
          const box = target.getBoundingClientRect();
          Object.defineProperties(event, {
            offsetX: { value: x - box.left },
            offsetY: { value: y - box.top },
          });
          target.dispatchEvent(event);
        };
        const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
        const onStage = (event) => stage.contains(event.target);
        const block = (event) => { event.stopImmediatePropagation(); if (event.cancelable) event.preventDefault(); };
        for (const type of ["touchstart", "touchmove", "touchend", "touchcancel"])
          addEventListener(type, (event) => { if (onStage(event)) block(event); }, { capture: true, passive: false });
        addEventListener("pointerdown", (event) => {
          if (event.pointerType !== "touch" || !onStage(event)) return;
          block(event);
          const t = { x: event.clientX, y: event.clientY, mode: null };
          touch = t;
          send("pointermove", t.x, t.y, -1, 0);
          t.timer = setTimeout(() => {
            if (touch === t && !t.mode) { t.mode = "menu"; send("pointerdown", t.x, t.y, 1, 4); }
          }, HOLD_MS);
        }, true);
        addEventListener("pointermove", (event) => {
          if (event.pointerType !== "touch" || !touch) return;
          block(event);
          const t = touch;
          if (!t.mode && Math.hypot(event.clientX - t.x, event.clientY - t.y) > SLOP) {
            clearTimeout(t.timer);
            t.mode = "drag";
            send("pointerdown", t.x, t.y, 0, 1);
          }
          if (t.mode) send("pointermove", event.clientX, event.clientY, -1, t.mode === "menu" ? 4 : 1);
        }, true);
        const lift = async (event) => {
          if (event.pointerType !== "touch" || !touch) return;
          block(event);
          const t = touch;
          touch = null;
          clearTimeout(t.timer);
          if (t.mode === "drag") send("pointerup", event.clientX, event.clientY, 0, 0);
          else if (t.mode === "menu") send("pointerup", event.clientX, event.clientY, 1, 0);
          else {
            await wait(40);
            send("pointerdown", t.x, t.y, 0, 1);
            await wait(CLICK_MS);
            send("pointerup", t.x, t.y, 0, 0);
          }
        };
        addEventListener("pointerup", lift, true);
        addEventListener("pointercancel", lift, true);

        // Shared memory needs cross-origin isolation, which
        // coi-serviceworker gives by reloading the page once.
        if (window.crossOriginIsolated) {
          const qtLoader = new QtLoader({
            canvasElements: [screen],
            moduleConfig: {
              preRun: [(module) => {
                for (const dir of emptyDirs) {
                  const parts = dir.split("/");
                  const name = parts.pop();
                  module.FS_createPath(["/init/hostfs", ...parts].join("/"), name, true, true);
                }
              }],
              print: (text) => {
                console.log(text);
                if (text.includes("HostFS: Registration")) ready();
              },
            },
            showLoader: (state) => { status.hidden = false; status.textContent = "Starting RISC OS… " + state; },
            showError: (text) => { status.hidden = false; status.textContent = text; },
            showExit: () => { status.hidden = false; status.textContent = "RISC OS has stopped: Restart starts it again."; },
            showCanvas: () => { status.hidden = true; },
          });
          qtLoader.loadEmscriptenModule("rpcemu-interpreter");
        } else {
          status.textContent = "Preparing RISC OS…";
        }

        // Restart throws away everything done since boot: the first click
        // asks, a second within a few seconds loads the page again.
        const restart = document.getElementById("restart");
        const restartLabel = restart.querySelector(".label");
        let armed = null;
        const disarm = () => { armed = null; restartLabel.textContent = "Restart"; restart.classList.remove("btn--armed"); };
        restart.addEventListener("click", () => {
          if (armed) { clearTimeout(armed); disarm(); location.reload(); }
          else {
            restartLabel.textContent = "Click again to restart";
            restart.classList.add("btn--armed");
            armed = setTimeout(disarm, 4000);
          }
        });
        const fullscreen = document.getElementById("fullscreen");
        fullscreen.addEventListener("click", () => {
          if (document.fullscreenElement) document.exitFullscreen();
          else document.documentElement.requestFullscreen();
        });
        document.addEventListener("fullscreenchange", () =>
          fullscreen.setAttribute("aria-pressed", String(!!document.fullscreenElement)));
      </script>
      """,
      extra_buttons: ""
    ]
  end

  defp assigns(:pdp11, %{disks: disks, scripts: scripts}) do
    options =
      Enum.map_join(disks, "\n", fn disk ->
        ~s(        <option value="#{disk.id}">#{disk.name}</option>)
      end)

    [
      engine: :pdp11,
      title: "PDP-11 — Unix V5 and 2.11BSD in your browser",
      name: "PDP-11",
      noun: "the PDP-11",
      badge: "PDP-11/70",
      licence: "pdp11",
      powered_by: "Unix",
      hint: "Pick Unix V5 or 2.11BSD in the System list; you are logged in as root",
      touch_hint: "Tap the console to type; turn the phone sideways for full-screen games",
      engine_head:
        ~s(<script>const CPU_TYPE = 70; // a PDP-11/70, as the emulator's own page sets</script>\n) <>
          Enum.map_join(
            ["fzstd.js" | scripts],
            "\n",
            &~s(<link rel="preload" href="#{&1}" as="fetch" crossorigin>)
          ) <>
          """

          <script>
            // pdp11.js starts its processor on an 80 ms timer as soon as it
            // runs; over the network iopage.js may not have arrived by then.
            // So the scripts are all fetched first, then run one after the
            // other in the same moment, in the emulator's own order.
            window.rhcScripts = Promise.all(
              #{JSON.encode!(["fzstd.js" | scripts])}.map((name) =>
                fetch(name).then((response) => response.text()).then((text) => [name, text]))
            ).then((loaded) => {
              for (const [name, text] of loaded) {
                const script = document.createElement("script");
                script.text = text + "\\n//# sourceURL=" + new URL(name, location.href);
                document.head.appendChild(script);
              }
            });
          </script>

          <style>
            #tty0_div { position: absolute; inset: 0; display: flex; flex-direction: column; }
            #tty0_div > p { margin: 0; font-size: 0; display: flex; flex-direction: column; flex: 1; min-height: 0; }
            #phone_keys { position: absolute; left: 0; top: 0; width: 1px; height: 1px; opacity: 0;
              border: 0; padding: 0; resize: none; font-size: 16px; }
            #tty0_textarea { flex: 1; min-height: 0; width: 100%; box-sizing: border-box; resize: none;
              background: #000; color: #4be04b; border: 0; padding: 6px; font-family: monospace; line-height: 1.2; }
            #tty0_buttons { display: flex; flex-wrap: wrap; gap: 2px; padding: 2px; background: #c0c0c0; }
            #tty0_buttons button { font: 11px monospace; }
            #keyboard { display: none !important; }
            #system { font: inherit; min-height: 26px; }
          </style>
          """,
      stage: ~s(  <div id="tty0_div"></div>),
      engine_script: """
      <script>
      window.rhcScripts.then(() => {
        const params = new URLSearchParams(location.search);
        if (params.get("embed") === "1") document.body.classList.add("embed");
        const stage = document.getElementById("stage");
        const status = document.getElementById("status");
        const systems = #{JSON.encode!(Map.new(disks, &{&1.id, &1.boot}))};
        const chosen = systems[params.get("system")] ? params.get("system") : #{JSON.encode!(hd(disks).id)};
        const picker = document.getElementById("system");
        picker.value = chosen;
        picker.addEventListener("change", () => {
          const next = new URLSearchParams(location.search);
          next.set("system", picker.value);
          location.search = next.toString();
        });

        // The console is the emulator's own textarea, made on its first
        // output; text goes in through its paste handler, as its Paste
        // button sends it.
        const console_ = () => document.getElementById("tty0_textarea");
        const screen = () => (console_() || {}).value || "";
        const type = (text) => {
          const data = new DataTransfer();
          data.setData("text", text);
          console_().dispatchEvent(new ClipboardEvent("paste", { clipboardData: data, bubbles: true, cancelable: true }));
        };

        // On a touch screen the phone's keyboard types into a field of the
        // page's own, as v86 keeps its phone keyboard, never into the console:
        // a phone's keyboard names no key for its letters (Android's says
        // "Unidentified"), so the terminal's keydown sends nothing, and it
        // writes its words into the field it types in, where they would stay
        // in the console's text. What the field gains is sent as it comes,
        // what it loses as DEL (the terminal's own Backspace); it holds one
        // space, so a Backspace always has something to take away.
        function phoneKeyboard(area) {
          const field = document.createElement("textarea");
          field.id = "phone_keys";
          field.setAttribute("aria-label", "Keyboard");
          for (const [name, value] of [["autocomplete", "off"], ["autocorrect", "off"], ["autocapitalize", "off"], ["spellcheck", "false"]])
            field.setAttribute(name, value);
          stage.appendChild(field);
          area.readOnly = true;
          area.addEventListener("focus", () => field.focus());
          const rest = " ";
          let sent = rest;
          let composing = false;
          const clear = () => { field.value = rest; sent = rest; };
          const send = () => {
            const now = field.value;
            let same = 0;
            while (same < now.length && same < sent.length && now[same] === sent[same]) same++;
            const out = "\\x7f".repeat(sent.length - same) + now.slice(same).replace(/\\n/g, "\\r");
            if (out) type(out);
            sent = now;
          };
          field.addEventListener("compositionstart", () => { composing = true; });
          field.addEventListener("compositionend", () => { composing = false; send(); clear(); });
          field.addEventListener("input", () => { send(); if (!composing) clear(); });
          field.addEventListener("keydown", (event) => {
            const control = event.ctrlKey && event.key.length === 1 ? event.key.toUpperCase().charCodeAt(0) - 64 : 0;
            const out = { Enter: "\\r", Escape: "\\x1b", Tab: "\\t" }[event.key] ||
              (control >= 1 && control <= 26 ? String.fromCharCode(control) : null);
            if (out) { event.preventDefault(); type(out); }
          });
          clear();
          field.focus();
        }
        const touch = matchMedia("(pointer: coarse)").matches;

        // 80 columns across the stage, whatever the window. On a touch screen held
        // upright 80 columns are ~7 px letters: there the letters stay readable
        // (11 px, ~50 columns) and long lines wrap; sideways, the 80 columns return.
        function fit() {
          const area = console_();
          const columns = (stage.clientWidth - 12) / 48.5;
          const smallest = matchMedia("(pointer: coarse)").matches ? 11 : 7;
          if (area) area.style.fontSize = Math.max(smallest, Math.min(20, columns)) + "px";
        }
        new ResizeObserver(fit).observe(stage);

        // The boot loader's prompt, then the system's own, are answered as
        // the emulator's README says: boot the disk, then log in as root.
        let ready;
        window.rhcPdp11 = { type, screen, ready: new Promise((resolve) => { ready = resolve; }) };
        const steps = [...systems[chosen], ["login:", "root\\r"], ["# ", null]];
        const watch = setInterval(() => {
          // Prompts are compared without the spaces after them.
          const tail = screen().slice(-80).trimEnd();
          if (!steps.length) return;
          const [prompt, answer] = steps[0];
          if (!tail.endsWith(prompt.trimEnd())) return;
          steps.shift();
          fit();
          if (answer) type(answer);
          else { clearInterval(watch); console_().focus(); if (touch) phoneKeyboard(console_()); ready(); }
        }, 250);
        // The boot is worth watching: the console shows it from the start.
        status.hidden = true;
        boot();

        const restart = document.getElementById("restart");
        const restartLabel = restart.querySelector(".label");
        let armed = null;
        const disarm = () => { armed = null; restartLabel.textContent = "Restart"; restart.classList.remove("btn--armed"); };
        restart.addEventListener("click", () => {
          if (armed) { clearTimeout(armed); disarm(); location.reload(); }
          else {
            restartLabel.textContent = "Click again to restart";
            restart.classList.add("btn--armed");
            armed = setTimeout(disarm, 4000);
          }
        });
        const fullscreen = document.getElementById("fullscreen");
        fullscreen.addEventListener("click", () => {
          if (document.fullscreenElement) document.exitFullscreen();
          else document.documentElement.requestFullscreen();
        });
        document.addEventListener("fullscreenchange", () =>
          fullscreen.setAttribute("aria-pressed", String(!!document.fullscreenElement)));
      });
      </script>
      """,
      extra_buttons: """
        <label class="btn" for="system" title="The system the PDP-11 boots">
          <span class="label">System</span>
          <select id="system">
      #{options}
          </select>
        </label>
      """
    ]
  end

  defp assigns(:atarist, %{disks: disks} = machine) do
    options =
      Enum.map_join(disks, "\n", fn disk ->
        ~s(        <option value="#{disk.id}">#{disk.name}</option>)
      end)

    [
      engine: :estyjs,
      title: "Atari ST — EmuTOS in your browser",
      name: "Atari ST",
      noun: "the Atari ST",
      badge: "EmuTOS #{machine.emutos}",
      licence: "atarist",
      powered_by: "EmuTOS",
      hint: "Pick a program in the Disk list: the ST starts it",
      engine_head:
        Enum.map_join(
          ~w(estyjs processor keyboard mfp fdc io bug display memory snapshot sound files js-unzip rawinflate),
          "\n",
          &~s(<script src="estyjs/#{&1}.js"></script>)
        ) <>
          """

          <style>
            #EstyJsOutput { position: fixed; left: 0; top: 0; image-rendering: pixelated; }
            #keyboard { display: none !important; }
            #disk { font: inherit; min-height: 26px; }
          </style>
          """,
      stage: ~s(  <canvas id="EstyJsOutput" width="640" height="400"></canvas>),
      engine_script: """
      <script>
        const params = new URLSearchParams(location.search);
        if (params.get("embed") === "1") document.body.classList.add("embed");
        const disks = #{JSON.encode!(Map.new(disks, &{&1.id, &1.url}))};
        // Disks whose program reads the arrows as keys: EstyJS sends the
        // arrows to the joystick unless told not to.
        const arrowKeys = #{JSON.encode!(for disk <- disks, disk[:keys] == "arrows", do: disk.id)};
        const stage = document.getElementById("stage");
        const status = document.getElementById("status");
        const canvas = document.getElementById("EstyJsOutput");

        // The screen, whatever the window, fitted inside the stage and centred.
        // It is placed against the window (fixed), not the stage: EstyJS reads
        // the pointer as pageX/pageY less the canvas' offsetLeft/offsetTop, which
        // for a canvas inside the stage left out the bars above it, and the
        // ST's pointer sat a toolbar's height below the mouse. On a touch screen
        // the phone pad (touchpad.js) lays the screen out instead.
        function fit() {
          const box = stage.getBoundingClientRect();
          const scale = Math.max(0.1, Math.min(box.width / 640, box.height / 400));
          canvas.style.width = 640 * scale + "px";
          canvas.style.height = 400 * scale + "px";
          canvas.style.left = box.left + (box.width - 640 * scale) / 2 + "px";
          canvas.style.top = box.top + (box.height - 400 * scale) / 2 + "px";
        }
        new ResizeObserver(fit).observe(stage);
        window.addEventListener("resize", fit);

        const estyjs = EstyJs("EstyJsOutput");
        estyjs.setRowSkip(false);
        estyjs.setMonoMonitor(false);
        status.hidden = true;

        // The program's floppy goes into drive A before TOS looks for it, so
        // its AUTO folder runs as the ST boots: the ST is held until the
        // whole disk is downloaded and in the drive, then started afresh. (A
        // floppy inserted while still downloading missed TOS's look at drive
        // A on a slow link, and the ST came up at its desktop.)
        const chosen = disks[params.get("disk")];
        let started = Promise.resolve();
        if (chosen) {
          estyjs.pauseResume();
          status.textContent = "Loading the floppy…";
          status.hidden = false;
          started = fetch(chosen)
            .then((response) => {
              if (!response.ok) throw new Error("the floppy did not download: " + response.status);
              return response.blob();
            })
            .then((blob) => {
              estyjs.openFloppyFile("A", new File([blob], chosen));
              // EstyJS reads the File with a FileReader: in memory, a moment.
              return new Promise((resolve) => setTimeout(resolve, 200));
            })
            .then(() => {
              status.hidden = true;
              estyjs.reset();
              estyjs.pauseResume();
            });
        }
        if (arrowKeys.includes(params.get("disk"))) estyjs.setJoystick(false);

        // A browser sends both Shift keys as 16, which EstyJS takes for the
        // ST's left Shift; it knows the right one as 901. A program that
        // reads the right Shift (Rayoïd fires with it) gets its own key.
        for (const type of ["keydown", "keyup"]) {
          window.addEventListener(type, (e) => {
            if (e.code !== "ShiftRight" || e.rhcShift) return;
            e.stopImmediatePropagation();
            e.preventDefault();
            const right = new KeyboardEvent(type, { key: "Shift", code: "ShiftRight", location: 2, bubbles: true, cancelable: true });
            Object.defineProperty(right, "keyCode", { get() { return 901; } });
            right.rhcShift = true;
            document.dispatchEvent(right);
          }, true);
        }
        const picker = document.getElementById("disk");
        picker.value = chosen ? params.get("disk") : "";
        picker.addEventListener("change", () => {
          const next = new URLSearchParams(location.search);
          if (picker.value) next.set("disk", picker.value); else next.delete("disk");
          location.search = next.toString();
        });

        // Tests and captures wait on this: EstyJS says nothing when it is up,
        // so the PC counts as ready a moment after it started with its floppy.
        window.rhcAtarist = {
          estyjs,
          ready: started.then(() => new Promise((resolve) => setTimeout(resolve, 1500)))
        };

        const sound = document.getElementById("sound");
        sound.addEventListener("click", () => {
          const on = estyjs.soundToggle();
          sound.setAttribute("aria-pressed", String(on));
          sound.querySelector(".label").textContent = on ? "Sound on" : "Sound off";
        });

        const restart = document.getElementById("restart");
        const restartLabel = restart.querySelector(".label");
        let armed = null;
        const disarm = () => { armed = null; restartLabel.textContent = "Restart"; restart.classList.remove("btn--armed"); };
        restart.addEventListener("click", () => {
          if (armed) { clearTimeout(armed); disarm(); location.reload(); }
          else {
            restartLabel.textContent = "Click again to restart";
            restart.classList.add("btn--armed");
            armed = setTimeout(disarm, 4000);
          }
        });
        const fullscreen = document.getElementById("fullscreen");
        fullscreen.addEventListener("click", () => {
          if (document.fullscreenElement) document.exitFullscreen();
          else document.documentElement.requestFullscreen();
        });
        document.addEventListener("fullscreenchange", () =>
          fullscreen.setAttribute("aria-pressed", String(!!document.fullscreenElement)));
      </script>
      """,
      extra_buttons: """
        <label class="btn" for="disk" title="The floppy in drive A">
          <span class="label">Disk</span>
          <select id="disk">
            <option value="">No disk: the desktop</option>
      #{options}
          </select>
        </label>
        <button type="button" class="btn" id="sound" aria-pressed="false" title="Sound">
          <svg data-icon="sound" class="icon" viewBox="0 0 16 16" shape-rendering="crispEdges" aria-hidden="true"><rect x="1" y="5" width="4" height="6" fill="#000"/><rect x="2" y="6" width="2" height="4" fill="#808080"/><rect x="5" y="4" width="1" height="8" fill="#000"/><rect x="6" y="3" width="1" height="10" fill="#000"/><rect x="7" y="2" width="1" height="12" fill="#000"/><rect x="5" y="5" width="2" height="6" fill="#c0c0c0"/><rect x="6" y="4" width="1" height="1" fill="#c0c0c0"/><rect x="6" y="11" width="1" height="1" fill="#c0c0c0"/><rect x="10" y="6" width="1" height="4" fill="#0000a8"/><rect x="11" y="5" width="1" height="1" fill="#0000a8"/><rect x="11" y="10" width="1" height="1" fill="#0000a8"/><rect x="12" y="3" width="1" height="1" fill="#1084d0"/><rect x="13" y="4" width="1" height="8" fill="#1084d0"/><rect x="12" y="12" width="1" height="1" fill="#1084d0"/></svg>
          <span class="label">Sound off</span>
        </button>
      """
    ]
  end

  defp ctrl_alt_del_button do
    """
      <button type="button" class="btn" id="ctrl-alt-del" title="Send Ctrl+Alt+Del">
        #{String.trim(@keyboard_icon)}
        <span class="label">Ctrl+Alt+Del</span>
      </button>
    """
  end

  defp mouse_and_ctrl_alt_del_js do
    mouse_lock_js() <>
      """
        document.getElementById("ctrl-alt-del").addEventListener("click", () => {
          emulator.keyboard_send_scancodes([0x1d, 0x38, 0xe0, 0x53, 0xe0, 0xd3, 0xb8, 0x9d]);
        });
      """
  end

  defp mouse_lock_js do
    """
      // v86 reads the mouse relative: a click on the screen locks the
      // pointer to it, as v86's own page does; Esc gives it back.
      container.addEventListener("click", () => {
        if (!matchMedia("(hover: none)").matches) emulator.lock_mouse();
      });

      // On a touch screen a tap clicks where the pointer is. The browser
      // turns a tap into a press and a release in the same instant, which a
      // system that reads its mouse by polling (KolibriOS) never sees: the
      // tap's own mouse events are cancelled and the press is held instead.
      let tapStart = null;
      container.addEventListener("touchstart", (event) => {
        const touch = event.changedTouches[0];
        tapStart = { x: touch.clientX, y: touch.clientY, at: performance.now() };
      }, { passive: true });
      container.addEventListener("touchend", (event) => {
        const touch = event.changedTouches[0];
        const start = tapStart;
        tapStart = null;
        if (!start || !touch) return;
        const moved = Math.hypot(touch.clientX - start.x, touch.clientY - start.y);
        if (moved > 10 || performance.now() - start.at > 500) return;
        event.preventDefault();
        emulator.bus.send("mouse-click", [true, false, false]);
        setTimeout(() => emulator.bus.send("mouse-click", [false, false, false]), #{@tap_hold_ms});
      });
    """
  end
end
