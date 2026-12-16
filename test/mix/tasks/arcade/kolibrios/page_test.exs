defmodule Mix.Tasks.Arcade.Kolibrios.PageTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildKolibrios

  @machine %{
    disk: %{url: "kolibri-ce36886f.img", size: 1_474_560},
    version: "0.7.7.0+8930",
    memory_mb: 128,
    vga_memory_mb: 8,
    acpi: false
  }

  setup do
    %{page: BuildKolibrios.page(@machine)}
  end

  test "boots the versioned floppy, with no hard disk and no saved state", %{page: page} do
    assert page =~ ~s("url":"kolibri-ce36886f.img")
    assert page =~ "fda: { url: disk.url, size: disk.size },"
    refute page =~ "hda:"
    refute page =~ "initial_state"
  end

  test "starts a 128 MiB machine", %{page: page} do
    assert page =~ "memory_size: 128 * 1024 * 1024"
    assert page =~ "vga_memory_size: 8 * 1024 * 1024"
    assert page =~ "acpi: false"
  end

  test "is the platform's window, named for KolibriOS and its version", %{page: page} do
    assert page =~ "RetroHexChat — KolibriOS"
    assert page =~ "KolibriOS 0.7.7.0+8930"
    assert page =~ ~s(href="../licenses/kolibrios.txt")
    assert page =~ "powered by KolibriOS"
  end

  test "locks the mouse on a click and sends Ctrl+Alt+Del from a button", %{page: page} do
    assert page =~ "emulator.lock_mouse()"
    assert page =~ ~s(id="ctrl-alt-del")
    assert page =~ "keyboard_send_scancodes"
  end

  test "Restart reboots; tests wait for the graphical desktop", %{page: page} do
    assert page =~ "emulator.restart();"
    assert page =~ "window.rhcKolibrios"
    assert page =~ ~S'add_listener("screen-set-size", ([, , bpp]) => { if (bpp > 0) resolve(); })'
  end

  # A PC driven by the mouse leaves a tap to the pointer; only its Keyboard
  # button opens the phone's keyboard.
  test "a tap on the screen does not open the phone's keyboard", %{page: page} do
    refute page =~ ~s[stage.addEventListener("click"]
    assert page =~ ~s[document.getElementById("keyboard").addEventListener("click"]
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
