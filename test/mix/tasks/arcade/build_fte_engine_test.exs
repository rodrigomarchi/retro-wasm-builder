defmodule Mix.Tasks.Arcade.BuildFteEngineTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildFteEngine
  alias Mix.Tasks.Arcade.GameData.LibreQuake

  # The parts of FTE's web/fteshell.html that BuildFteEngine.shell/3 rewrites.
  @shell """
  <script>
  if ("serviceWorker" in navigator)
      navigator.serviceWorker.register("fte_pwa_sw.js", { scope: "./" }).catch((error) => {});
  var Module = {
  \tfiles:
  \t{\t//example files
  //\t\t"id1/pak0.pak": "pak0.pak",
  \t},
  //\tautostart: true,
  \tprint: function(msg)
  \t{
  \t\tconsole.log(msg);
  \t},
  };
  </script>
  """

  test "lists the game's files, starts on its own and passes the args" do
    page =
      BuildFteEngine.shell(@shell, ["id1/pak0.pak", "id1/music/track02.ogg"], [
        "+exec",
        "rhc_web.cfg"
      ])

    assert page =~
             ~s|\t\t"id1/pak0.pak": rhcFetch("id1/pak0.pak"),\n\t\t"id1/music/track02.ogg": rhcFetch("id1/music/track02.ogg")\n\t},|

    assert page =~ "\tautostart: true,\n"
    assert page =~ ~s|\targuments: ["+exec","rhc_web.cfg"],\n\tprint: function(msg)|
    refute page =~ "example files"
  end

  test "reads FTE's shell as checked in, with CRLF line ends" do
    page = BuildFteEngine.shell(String.replace(@shell, "\n", "\r\n"), ["id1/pak0.pak"], [])
    assert page =~ ~s|\t\t"id1/pak0.pak": rhcFetch("id1/pak0.pak")\n|
    refute page =~ "\r"
  end

  test "defines the download queue before the Module that uses it" do
    page = BuildFteEngine.shell(@shell, ["id1/pak0.pak"], [])
    {queue, _} = :binary.match(page, "function rhcFetch(url)")
    {module, _} = :binary.match(page, "var Module = {")
    assert queue < module
  end

  test "drops the service worker registration" do
    page = BuildFteEngine.shell(@shell, [], [])
    refute page =~ "serviceWorker"
    assert page =~ "<script>\nvar rhcQueue"
  end

  test "refuses a shell without the files block" do
    assert_raise ArgumentError, fn -> BuildFteEngine.shell("<html></html>", [], []) end
  end

  test "LibreQuake's page runs the config that makes the pad's keys work" do
    assert LibreQuake.args() == ["+exec", "rhc_web.cfg"]
    cfg = LibreQuake.web_cfg()

    for line <- [
          ~s{bind LEFTARROW "+left"},
          ~s{bind RIGHTARROW "+right"},
          ~s{bind UPARROW "+forward"},
          ~s{bind CTRL "+attack"}
        ] do
      assert cfg =~ line
    end
  end
end
