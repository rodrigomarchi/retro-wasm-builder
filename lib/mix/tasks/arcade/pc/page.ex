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

  @hard_disk_js "    hda: { url: disk.url, size: disk.size, async: true, use_parts: true, fixed_chunk_size: disk.chunk_size },"

  @doc """
  The page of `system` (`:dos`, `:reactos` or `:kolibrios`) for `machine`:
  its disk (`url`, `size` and, for a hard disk in parts, `chunk_size`) and,
  for ReactOS, the saved state's file.
  """
  @spec render(:dos | :reactos | :kolibrios, map()) :: String.t()
  def render(system, machine) do
    assigns =
      for {key, value} <- assigns(system, machine),
          do: {key, String.trim_trailing(value)}

    EEx.eval_file(@template, assigns: assigns)
  end

  defp assigns(:dos, %{disk: disk}) do
    [
      title: "DOS Prompt — FreeDOS in your browser",
      name: "DOS Prompt",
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

  defp ctrl_alt_del_button do
    """
      <button type="button" class="btn" id="ctrl-alt-del" title="Send Ctrl+Alt+Del">
        #{String.trim(@keyboard_icon)}
        <span class="label">Ctrl+Alt+Del</span>
      </button>
    """
  end

  defp mouse_and_ctrl_alt_del_js do
    """
      // v86 reads the mouse relative: a click on the screen locks the
      // pointer to it, as v86's own page does; Esc gives it back.
      container.addEventListener("click", () => {
        if (!matchMedia("(hover: none)").matches) emulator.lock_mouse();
      });
      document.getElementById("ctrl-alt-del").addEventListener("click", () => {
        emulator.keyboard_send_scancodes([0x1d, 0x38, 0xe0, 0x53, 0xe0, 0xd3, 0xb8, 0x9d]);
      });
    """
  end
end
