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
      BuildFteEngine.shell(
        @shell,
        [{"id1/pak0.pak", 94_730_968}, {"id1/music/track02.ogg", 1_427_147}],
        [
          "+exec",
          "rhc_web.cfg"
        ]
      )

    assert page =~
             ~s|\t\t"id1/pak0.pak": rhcFetch("id1/pak0.pak", 94730968),\n\t\t"id1/music/track02.ogg": rhcFetch("id1/music/track02.ogg", 1427147)\n\t},|

    assert page =~ "\tautostart: true,\n"

    assert page =~
             ~s|\targuments: ["+exec","rhc_web.cfg"].concat(rhcQueryArgs()),\n\tprint: function(msg)|

    refute page =~ "example files"
  end

  test "reads FTE's shell as checked in, with CRLF line ends" do
    page = BuildFteEngine.shell(String.replace(@shell, "\n", "\r\n"), [{"id1/pak0.pak", 10}], [])
    assert page =~ ~s|\t\t"id1/pak0.pak": rhcFetch("id1/pak0.pak", 10)\n|
    refute page =~ "\r"
  end

  test "defines the download queue before the Module that uses it" do
    page = BuildFteEngine.shell(@shell, [{"id1/pak0.pak", 10}], [])
    {queue, _} = :binary.match(page, "function rhcFetch(url, size)")
    {module, _} = :binary.match(page, "var Module = {")
    assert queue < module
  end

  test "drops the service worker registration" do
    page = BuildFteEngine.shell(@shell, [], [])
    refute page =~ "serviceWorker"
    assert page =~ "<script>\nfunction rhcQueryArgs()"
  end

  # The static host serves gzipped copies: Content-Length is then the compressed
  # size, and a loader that sized its buffer by it cut every pak short.
  test "checks each download against the size the build wrote, not Content-Length" do
    page = BuildFteEngine.shell(@shell, [{"id1/pak0.pak", 10}], [])
    refute page =~ "content-length"
    assert page =~ "if (loaded !== size)"
  end

  test "adds the address's query to the command line, unless another page linked here" do
    page = BuildFteEngine.shell(@shell, [], [])
    assert page =~ "function rhcQueryArgs()"
    assert page =~ ~s|return query && !document.referrer ? query.split(" ") : [];|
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
