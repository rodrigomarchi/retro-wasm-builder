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

  # A phone's keyboard names no key for its letters (Android), so the
  # terminal's keydown sends nothing, and it writes its words into the field
  # it types in: on a touch screen it types into a field of the page's own,
  # whose gains are sent and whose losses are DEL, and the console is read-only.
  test "on a touch screen the phone's keyboard types into a field of its own", %{page: page} do
    assert page =~ ~S[matchMedia("(pointer: coarse)").matches]
    assert page =~ "if (touch) phoneKeyboard(console_());"
    assert page =~ ~S[field.id = "phone_keys"]
    assert page =~ "area.readOnly = true;"
    assert page =~ ~S[area.addEventListener("focus", () => field.focus())]
    assert page =~ ~S["\x7f".repeat(sent.length - same)]
    assert page =~ ~S[field.addEventListener("compositionend"]
    assert page =~ ~S[Enter: "\r", Escape: "\x1b", Tab: "\t"]
  end

  # 80 columns on a phone held upright are ~7 px letters: a touch screen keeps
  # 11 px (long lines wrap), and says how to get the 80 columns back.
  test "a touch screen keeps the console's letters readable", %{page: page} do
    assert page =~ ~S[const smallest = matchMedia("(pointer: coarse)").matches ? 11 : 7;]
    assert page =~ "turn the phone sideways for full-screen games"
    assert page =~ ~s(class="hint-touch")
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
