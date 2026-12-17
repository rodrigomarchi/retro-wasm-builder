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
    assert page =~ ~S|estyjs.openFloppyFile("A", new File([blob], chosen))|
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

  test "places the screen against the window, so EstyJS's pointer lands under the mouse", %{
    page: page
  } do
    # EstyJS reads the pointer as pageY - canvas.offsetTop: an offset from the
    # stage put the ST's pointer a toolbar's height below the mouse.
    assert page =~ "#EstyJsOutput { position: fixed;"
    assert page =~ "const box = stage.getBoundingClientRect();"
    assert page =~ ~s[canvas.style.top = box.top + (box.height - 400 * scale) / 2 + "px";]
  end

  test "the sound button shows an icon, as a phone hides its words", %{page: page} do
    assert page =~ ~r/id="sound"[^>]*>\s*<svg data-icon="sound"/
  end

  test "a disk that reads the arrows as keys turns EstyJS's arrow joystick off", %{page: page} do
    assert page =~ ~s(const arrowKeys = [];)

    page =
      BuildAtarist.page(%{
        @machine
        | disks: [%{id: "rayoid", name: "Rayoïd", url: "r.st", keys: "arrows"}]
      })

    assert page =~ ~s(const arrowKeys = ["rayoid"];)
    assert page =~ "estyjs.setJoystick(false)"
  end

  test "the right Shift reaches the ST as its own key", %{page: page} do
    # EstyJS knows the ST's right Shift (keyCode 901) but a browser sends
    # both Shifts as 16, the left one.
    assert page =~ ~s(e.code !== "ShiftRight")
    assert page =~ "return 901;"
  end

  test "the ST waits for its floppy: paused until the disk is in drive A, then started", %{
    page: page
  } do
    # Inserted 300 ms after the start, a floppy still downloading missed
    # TOS's look at drive A on a slow link, and the ST came up at its desktop.
    assert page =~ "estyjs.pauseResume();"
    assert page =~ ~S|estyjs.openFloppyFile("A", new File([blob], chosen));|
    assert page =~ "estyjs.reset();"
    refute page =~ ~S|setTimeout(() => estyjs.openFloppyFile("A", chosen), 300)|
  end
end
