defmodule Mix.Tasks.Arcade.Riscos.PageTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildRiscos

  @machine %{version: "5.30", empty_dirs: ["!Boot/RO530Hook/Res", "Public"]}

  setup do
    %{page: BuildRiscos.page(@machine)}
  end

  test "loads coi-serviceworker first, then Qt's loader, and no v86", %{page: page} do
    [head, _] = String.split(page, "</head>", parts: 2)
    assert head =~ ~s(<script src="coi-serviceworker.js"></script>)
    assert head =~ ~s(<script src="qtloader.js"></script>)
    refute page =~ "libv86.js"
  end

  test "starts RPCEmu only once the page is cross-origin isolated", %{page: page} do
    assert page =~ "if (window.crossOriginIsolated)"
    assert page =~ ~s[qtLoader.loadEmscriptenModule("rpcemu-interpreter")]
  end

  test "makes again the folders the data packer drops, before RPCEmu starts", %{page: page} do
    assert page =~ ~s(const emptyDirs = ["!Boot/RO530Hook/Res","Public"];)
    assert page =~ "module.FS_createPath"
  end

  test "is the platform's window, named for RISC OS and its version", %{page: page} do
    assert page =~ "RetroHexChat — RISC OS"
    assert page =~ "RISC OS 5.30"
    assert page =~ ~s(href="../licenses/riscos.txt")
    assert page =~ ~s(<div id="screen"></div>)
  end

  test "is ready when HostFS registers; Restart loads the page again", %{page: page} do
    assert page =~ "window.rhcRiscos"
    assert page =~ ~s[text.includes("HostFS: Registration")]
    assert page =~ "location.reload();"
  end

  test "on a touch screen, is laid out wide enough for RPCEmu's whole window", %{page: page} do
    assert page =~ ~s[matchMedia("(hover: none)")]
    assert page =~ ~s[viewport.setAttribute("content", "width=" + width)]
    assert page =~ "Math.max(800,"
    # Qt's canvas is striped below a pixel ratio of 1 at the page's zoom.
    assert page =~ ~s[Object.defineProperty(window, "devicePixelRatio"]
  end

  test "turns a finger into RISC OS's mouse: tap, drag, and a hold for Menu", %{page: page} do
    assert page =~ "touch-action: none"
    # A held finger presses the middle button (Menu); a tap holds Select a moment.
    assert page =~ ~s[send("pointerdown", t.x, t.y, 1, 4)]
    assert page =~ "await wait(CLICK_MS);"
    # Qt draws in a shadow root: events go to the element under the finger there.
    assert page =~ "(screen.shadowRoot || document).elementFromPoint(x, y)"
    # Qt reads offsetX/Y, which the page sets on the events it makes.
    assert page =~ "offsetX: { value: x - box.left }"
  end

  test "tells a finger how it drives the PC, and a mouse about the middle button", %{page: page} do
    assert page =~
             ~s(<span class="hint-touch">Tap to click, tap twice to open; hold a finger still for a menu</span>)

    assert page =~ ~s[<span class="hint-mouse">Middle mouse button (the wheel) opens RISC OS]
  end

  test "a short, wide window puts the page's bars in a column, so RPCEmu's 624 px fit" do
    page = BuildRiscos.page(%{version: "5.30", empty_dirs: []})
    assert page =~ "@media (hover: hover) and (max-height: 720px) and (min-width: 1040px)"
    assert page =~ "grid-template-columns: 230px 1fr;"
    assert page =~ "html #stage { grid-column: 2; grid-row: 1 / 4; }"
  end
end
