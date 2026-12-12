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
end
