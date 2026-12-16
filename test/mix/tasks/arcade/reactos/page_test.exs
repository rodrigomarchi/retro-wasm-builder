defmodule Mix.Tasks.Arcade.Reactos.PageTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildReactos

  @machine %{
    disk: %{url: "disk-ec6f5a23/hda.img.zst", size: 1_073_741_824, chunk_size: 262_144},
    state: "state-ec6f5a23-v86-0.5.494.bin.zst",
    version: "0.4.16",
    memory_mb: 512,
    vga_memory_mb: 8,
    acpi: true,
    uart1: true
  }

  setup do
    %{page: BuildReactos.page(@machine)}
  end

  test "points v86 at the versioned disk in parts and at the saved state", %{page: page} do
    assert page =~ ~s("url":"disk-ec6f5a23/hda.img.zst")
    assert page =~ "use_parts: true"
    assert page =~ ~s(initial_state: { url: "state-ec6f5a23-v86-0.5.494.bin.zst" })
  end

  # The state only restores into the machine it was saved from.
  test "starts the machine the state was saved from: 512 MiB, ACPI, COM2", %{page: page} do
    assert page =~ "memory_size: 512 * 1024 * 1024"
    assert page =~ "vga_memory_size: 8 * 1024 * 1024"
    assert page =~ "acpi: true"
    assert page =~ "uart1: true"
  end

  test "is the platform's window, named for ReactOS and its version", %{page: page} do
    assert page =~ "RetroHexChat — ReactOS"
    assert page =~ "ReactOS 0.4.16"
    assert page =~ ~s(href="../licenses/reactos.txt")
    assert page =~ "powered by ReactOS"
  end

  test "a click on the screen locks the mouse to it, except on a touch screen", %{page: page} do
    assert page =~ "emulator.lock_mouse()"
    assert page =~ ~s[matchMedia("(hover: none)")]
    assert page =~ "<kbd>Esc</kbd> gives it back"
  end

  test "sends Ctrl+Alt+Del from a button, which the browser keeps for itself", %{page: page} do
    assert page =~ ~s(id="ctrl-alt-del")
    assert page =~ "keyboard_send_scancodes"
  end

  test "Restart loads the saved desktop again; tests wait for it to be running", %{page: page} do
    assert page =~ "location.reload();"
    assert page =~ "window.rhcReactos"
    assert page =~ ~s[add_listener("emulator-started"]
  end

  test "tells a touch screen how a finger drives the pointer, instead of the mouse's hint", %{
    page: page
  } do
    assert page =~ ~s(<span class="hint-touch">Drag a finger to move the pointer; tap to click)
    assert page =~ ~s(.hint-touch + .hint-mouse { display: none; })
  end

  test "a tap holds the mouse button long enough for a system that polls it", %{page: page} do
    assert page =~ ~s(addEventListener("touchend")
    assert page =~ "event.preventDefault();"
    assert page =~ ~s{emulator.bus.send("mouse-click", [false, false, false]), 120)}
  end
end
