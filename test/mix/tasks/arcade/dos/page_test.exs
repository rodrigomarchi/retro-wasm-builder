defmodule Mix.Tasks.Arcade.Dos.PageTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildDos

  @disk %{url: "disk-15df563d/hda.img.zst", size: 537_919_488, chunk_size: 262_144}

  setup do
    %{page: BuildDos.page(@disk)}
  end

  test "points v86 at the versioned disk, its size and part size, in parts", %{page: page} do
    assert page =~ ~s("url":"disk-15df563d/hda.img.zst")
    assert page =~ ~s("size":537919488)
    assert page =~ ~s("chunk_size":262144)
    assert page =~ "use_parts: true"
    assert page =~ "fixed_chunk_size: disk.chunk_size"
  end

  test "boots the PC the boot check boots: our BIOS, 64 MiB, no ACPI", %{page: page} do
    assert page =~ ~s(bios: { url: "seabios.bin" })
    assert page =~ ~s(vga_bios: { url: "vgabios.bin" })
    assert page =~ "memory_size: 64 * 1024 * 1024"
    assert page =~ "acpi: false"
  end

  test "starts the engine and BIOS downloads at once, not one after another", %{page: page} do
    assert page =~ ~s(<link rel="preload" href="libv86.js" as="script">)
    assert page =~ ~s(<link rel="preload" href="v86.wasm" as="fetch" crossorigin>)
    assert page =~ ~s(<link rel="preload" href="seabios.bin" as="fetch" crossorigin>)
    assert page =~ ~s(<link rel="preload" href="vgabios.bin" as="fetch" crossorigin>)
  end

  test "loads v86 as a classic script, which any static host serves with a script type" do
    assert page_has?(~s(<script src="libv86.js"></script>))
    refute page_has?("libv86.mjs")
  end

  test "hands the PC its key bytes one at a time, a gap apart", %{page: page} do
    # A program that reads the keyboard port itself (DJGPP's Vim) reads a
    # make and a break that arrive together as two keys.
    assert page =~ ~s|if (name !== "keyboard-code") return busSend|
    assert page =~ "KEY_GAP_MS = 30"
  end

  defp page_has?(text), do: BuildDos.page(@disk) =~ text

  # A row's colours run past its 14px (that hides seams between rows when the
  # screen is scaled), so the next row covered what hangs below a baseline: an
  # underscore vanished. Each row is drawn over the one below it.
  test "each text row is drawn over the next, so an underscore shows" do
    assert page_has?("#screen_container > div > div { position: relative; }")
    assert page_has?("#screen_container > div > div:nth-child(1) { z-index: 60; }")
    assert page_has?("#screen_container > div > div:nth-child(25) { z-index: 36; }")
    assert page_has?("#screen_container > div > div:nth-child(50) { z-index: 11; }")
  end

  # A phone opens its keyboard only for a text field, and v86 takes keys only
  # from one with the class phone_keyboard — its own demo's way, copied.
  test "a tap on the screen gives the keyboard to a hidden phone_keyboard field" do
    assert page_has?(~s(<textarea class="phone_keyboard"))
    assert page_has?(~s(autocapitalize="off"))
    assert page_has?("phoneKeyboard.focus()")
  end

  describe "the PC's tab, framed as a window of the platform" do
    test "a title bar with RetroHexChat's hex stone, the program's name and the FreeDOS version" do
      assert page_has?(~s(<header class="titlebar"))
      assert page_has?(~s(data-icon="hex-stone"))
      assert page_has?("RetroHexChat — DOS Prompt")
      assert page_has?("FreeDOS 1.4")
    end

    test "every button and link of the toolbar carries an icon" do
      for id <- ~w(restart fullscreen keyboard licences source) do
        assert BuildDos.page(@disk) =~ ~r{id="#{id}"[^>]*>\s*<svg}, "#{id} has no icon"
      end
    end

    test "a status bar says nothing is saved, the keyboard is American, and what to type" do
      assert page_has?(~s(<footer class="statusbar"))
      assert page_has?("Nothing is saved")
      assert page_has?("US keyboard")
      assert page_has?("HELP")
    end

    test "the keyboard button is for touch screens, and gives the keyboard to the PC" do
      assert page_has?("@media (hover: none)")
      assert page_has?(~s|getElementById("keyboard").addEventListener|)
    end
  end

  # Its display: flex beat the hidden attribute: the notice stayed, behind the
  # screen on a desktop and in plain sight under it on a phone.
  test "the starting notice really goes once the PC has started" do
    assert page_has?("#status[hidden] { display: none; }")
  end

  # On a narrow screen the buttons show only their icons: an armed Restart
  # whose only change was its hidden label looked as if the tap did nothing.
  test "an armed Restart shows itself, its label included, on a narrow screen too" do
    assert page_has?(".btn--armed { color: #fff; background: #a00000; }")
    assert page_has?(".btn.btn--armed .label { display: inline; }")
  end

  test "on a phone held upright the screen sits at the top, clear of the keyboard" do
    assert page_has?("const upright = stage.clientHeight > stage.clientWidth;")
  end

  # Placed at the middle with an automatic width, the screen was measured
  # against half the page: at 1280 px an 80-column text screen (672 px) read
  # as 640, so it was scaled and centred a little off.
  test "measures the screen at its own width and centres it in pixels" do
    assert page_has?("width: max-content")
    assert page_has?("translate(${x}px, ${y}px) scale(${scale})")
    refute page_has?("left: 50%")
  end

  test "carries its own viewport, since the touch pad that would add one is not there", %{
    page: page
  } do
    assert page =~ ~s(<meta name="viewport")
  end

  # Captures of the programs and measurements take the screen alone.
  test "?embed=1 shows only the screen, no window around it", %{page: page} do
    assert page =~ ~s[params.get("embed") === "1"]

    assert page =~
             "body.embed .titlebar, body.embed .toolbar, body.embed .statusbar { display: none; }"
  end

  test "resumes the sound on the first key or touch inside it", %{page: page} do
    assert page =~ "speaker_adapter"
    assert page =~ "audio_context"
    assert page =~ ~s[addEventListener("keydown", unlock, { once: true })]
    assert page =~ ~s[addEventListener("pointerdown", unlock, { once: true })]
  end

  test "lets tests and captures wait for C:\\> instead of the clock", %{page: page} do
    assert page =~ "window.rhcDos"
    assert page =~ "RHC-READY"
  end

  test "asks before Restart throws the session away", %{page: page} do
    assert page =~ "Click again to restart"
  end

  test "links the licences and the source", %{page: page} do
    assert page =~ ~s(href="../licenses/freedos.txt")
    assert page =~ ~s(href="source/")
    assert page =~ "powered by FreeDOS"
  end

  # A typed PC: a tap on the screen opens the phone's keyboard.
  test "a tap on the screen opens the phone's keyboard", %{page: page} do
    assert page =~ ~s[stage.addEventListener("click"]
  end
end
