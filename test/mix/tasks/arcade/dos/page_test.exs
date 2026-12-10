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

  defp page_has?(text), do: BuildDos.page(@disk) =~ text

  # A phone opens its keyboard only for a text field, and v86 takes keys only
  # from one with the class phone_keyboard — its own demo's way, copied.
  test "a tap on the screen gives the keyboard to a hidden phone_keyboard field" do
    assert page_has?(~s(<textarea class="phone_keyboard"))
    assert page_has?(~s(autocapitalize="off"))
    assert page_has?("phoneKeyboard.focus()")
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

  test "inside the chat's window (?embed=1) shows only the screen", %{page: page} do
    assert page =~ ~s[params.get("embed") === "1"]
    assert page =~ "body.embed #bar { display: none; }"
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
end
