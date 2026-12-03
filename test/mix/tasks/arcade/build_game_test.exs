defmodule Mix.Tasks.Arcade.BuildGameTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildGame
  alias Mix.Tasks.Arcade.GameData.Freedm
  alias Mix.Tasks.Arcade.GameData.LibreQuake

  # Qwasm's shell: Module.arguments comes from the query string, then index.js.
  @shell ~S|<html><body><script>var Module={};Module.arguments=window.location.search.length>1?window.location.search.substr(1).split("&"):[]</script><script async src=index.js></script></body></html>|

  test "bakes the default args right before the engine script" do
    html = BuildGame.inject_args(@shell, ["-game", "lq1", "+map", "start"])

    expected =
      "<script>Module.arguments.length||" <>
        ~s{(Module.arguments=["-game","lq1","+map","start"])</script>} <>
        "<!-- rhc-args:end --><script async src=index.js>"

    assert html =~ expected

    # The shell's own query-string parsing stays, so a ?-arg URL still wins.
    assert html =~ "window.location.search"
  end

  test "is idempotent" do
    once = BuildGame.inject_args(@shell, ["-game", "lq1"])
    assert BuildGame.inject_args(once, ["-game", "lq1"]) == once
  end

  test "refuses a shell without the engine script" do
    assert_raise ArgumentError, fn -> BuildGame.inject_args("<html></html>", ["-x"]) end
  end

  test "LibreQuake starts its own gamedir with a bigger hunk on the hub map" do
    args = LibreQuake.args()
    assert ["-game", "lq1" | _] = args
    assert "-heapsize" in args
    assert Enum.take(args, -2) == ["+map", "start"]
  end

  test "FreeDM starts on its first map, past the attract demo" do
    assert Freedm.args() == ["-warp", "1"]
  end
end
