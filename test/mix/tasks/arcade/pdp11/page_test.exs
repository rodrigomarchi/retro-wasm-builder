defmodule Mix.Tasks.Arcade.Pdp11.PageTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildPdp11

  @machine %{
    disks: [
      %{id: "bsd211", name: "2.11BSD", boot: [["Boot> ", "boot rp1\r"]]},
      %{id: "v5", name: "Unix V5", boot: [["Boot> ", "boot rk0\r"], ["@", "unix\r"]]}
    ],
    scripts: BuildPdp11.load_order(~w(vt11.js iopage.js fpp.js pdp11.js vt52.js bootcode.js))
  }

  setup do
    %{page: BuildPdp11.page(@machine)}
  end

  # The emulator's own page sets CPU_TYPE before its scripts and loads them
  # in this order. Ours fetches them all first and runs them together:
  # pdp11.js starts its processor on an 80 ms timer, which over the network
  # can fire before iopage.js has arrived.
  test "fetches the emulator's scripts first, then runs them in its own order", %{page: page} do
    assert page =~
             ~s(["fzstd.js","bootcode.js","vt52.js","pdp11.js","fpp.js","iopage.js","vt11.js"])

    {cpu, _} = :binary.match(page, "const CPU_TYPE = 70;")
    {loader, _} = :binary.match(page, "window.rhcScripts = Promise.all(")
    assert cpu < loader
    assert page =~ "window.rhcScripts.then(() => {"
    refute page =~ ~s(<script src="pdp11.js">)
    refute page =~ "libv86.js"
  end

  test "the console is the emulator's own, in the stage", %{page: page} do
    assert page =~ ~s(<div id="tty0_div"></div>)
    assert page =~ ~s(new ClipboardEvent("paste")
  end

  test "lists the systems, 2.11BSD first, and boots the one chosen", %{page: page} do
    assert page =~ ~s(<select id="system">)
    {bsd, _} = :binary.match(page, ~s(<option value="bsd211">2.11BSD</option>))
    {v5, _} = :binary.match(page, ~s(<option value="v5">Unix V5</option>))
    assert bsd < v5
    assert page =~ ~s("boot rp1\\r")
    assert page =~ ~s("unix\\r")
  end

  test "logs in as root, then counts as ready at the shell's prompt", %{page: page} do
    assert page =~ ~s(["login:", "root\\r"])
    assert page =~ "window.rhcPdp11"
    assert page =~ ~s(["# ", null])
    # A prompt is matched without the spaces after it ("login: " on screen).
    assert page =~ "tail.endsWith(prompt.trimEnd())"
  end

  test "is the platform's window, named for the PDP-11", %{page: page} do
    assert page =~ "RetroHexChat — PDP-11"
    assert page =~ ~s(href="../licenses/pdp11.txt")
    assert page =~ "powered by Unix"
  end
end
