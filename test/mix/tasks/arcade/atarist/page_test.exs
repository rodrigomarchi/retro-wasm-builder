defmodule Mix.Tasks.Arcade.Atarist.PageTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildAtarist

  @machine %{
    emutos: "1.4",
    disks: [%{id: "nova", name: "Nova Defense", url: "nova-81ce9289.st"}]
  }

  setup do
    %{page: BuildAtarist.page(@machine)}
  end

  test "loads EstyJS's scripts and no v86", %{page: page} do
    assert page =~ ~s(<script src="estyjs/estyjs.js"></script>)
    assert page =~ ~s(<script src="estyjs/fdc.js"></script>)
    refute page =~ "libv86.js"
    assert page =~ ~s(<canvas id="EstyJsOutput" width="640" height="400"></canvas>)
  end

  test "lists the disks in the toolbar, the desktop first", %{page: page} do
    assert page =~ ~s(<option value="">No disk: the desktop</option>)
    assert page =~ ~s(<option value="nova">Nova Defense</option>)
    assert page =~ ~s(const disks = {"nova":"nova-81ce9289.st"};)
  end

  test "puts the chosen disk in drive A as the ST boots, and reloads to change it", %{page: page} do
    assert page =~ ~s[estyjs.openFloppyFile("A", chosen)]
    assert page =~ "location.search = next.toString();"
  end

  test "is the platform's window, named for the Atari ST and EmuTOS", %{page: page} do
    assert page =~ "RetroHexChat — Atari ST"
    assert page =~ "EmuTOS 1.4"
    assert page =~ ~s(href="../licenses/atarist.txt")
  end

  test "has a sound button and is ready for tests through window.rhcAtarist", %{page: page} do
    assert page =~ ~s(id="sound")
    assert page =~ "estyjs.soundToggle()"
    assert page =~ "window.rhcAtarist"
  end
end
