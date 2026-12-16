defmodule Mix.Tasks.Arcade.Dsl.PageTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildDsl

  @machine %{
    disk: %{url: "dsl-e60d8205.iso", size: 52_824_064},
    version: "4.11 RC2",
    memory_mb: 256,
    vga_memory_mb: 8,
    acpi: false
  }

  setup do
    %{page: BuildDsl.page(@machine)}
  end

  # The static host answers byte ranges; v86 reads the CD as it needs it
  # instead of downloading all 50 MB before the boot.
  test "boots the versioned CD, read by range, with no hard disk and no saved state", %{
    page: page
  } do
    assert page =~ ~s("url":"dsl-e60d8205.iso")
    assert page =~ "cdrom: { url: disk.url, size: disk.size, async: true },"
    refute page =~ "hda:"
    refute page =~ "fda:"
    refute page =~ "initial_state"
  end

  test "starts a 256 MiB machine", %{page: page} do
    assert page =~ "memory_size: 256 * 1024 * 1024"
    assert page =~ "vga_memory_size: 8 * 1024 * 1024"
  end

  test "is the platform's window, named for DSL and its version", %{page: page} do
    assert page =~ "RetroHexChat — Damn Small Linux"
    assert page =~ "DSL 4.11 RC2"
    assert page =~ ~s(href="../licenses/dsl.txt")
    assert page =~ "powered by Damn Small Linux"
    assert page =~ "<kbd>Enter</kbd> skips the boot prompt"
  end

  # DSL's inittab gives Ctrl+Alt+Del to "/etc/init 0": a button sending it
  # would switch the PC off.
  test "locks the mouse on a click, and has no Ctrl+Alt+Del button", %{page: page} do
    assert page =~ "emulator.lock_mouse()"
    refute page =~ ~s(id="ctrl-alt-del")
    refute page =~ "0xe0, 0x53"
  end

  test "Restart reboots; tests wait for the graphical desktop", %{page: page} do
    assert page =~ "emulator.restart();"
    assert page =~ "window.rhcDsl"
  end

  test "a tap on the screen does not open the phone's keyboard", %{page: page} do
    refute page =~ ~s[stage.addEventListener("click"]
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
