defmodule Mix.Tasks.Arcade.BuildDosTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildDos

  # Every file the launchers and the root copies point at, as the plan has them.
  defp drive do
    targets = for {_name, target} <- BuildDos.launchers(), into: %{}, do: {target, "MZ"}

    games =
      for %{id: id, dir: dir, exe: exe} <- BuildDos.games(), into: %{} do
        {"GAMES/#{dir}/#{exe}", "MZ #{id}"}
      end

    targets
    |> Map.merge(games)
    |> Map.merge(%{
      "DEVEL/BWBASIC/DOS4GW.EXE" => "4GW",
      "FDOS/BIN/KERNL386.SYS" => "kernel",
      "FDOS/BIN/COMMAND.COM" => "shell"
    })
  end

  test "each language without a launcher of its own gets a .COM one in the links folder" do
    files = BuildDos.our_files(drive(), "LAUNCH")

    assert files["FDOS/LINKS/FBC.COM"] == "LAUNCHC:\\DEVEL\\FBC\\FBC.EXE\0"
    assert files["FDOS/LINKS/LUA.COM"] == "LAUNCHC:\\DEVEL\\LUA\\BIN\\LUA.EXE\0"
    assert files["FDOS/LINKS/SQLITE3.COM"] == "LAUNCHC:\\DEVEL\\SQLITE\\SQLITE3.EXE\0"

    for {name, _target} <- BuildDos.launchers() do
      assert Map.has_key?(files, "FDOS/LINKS/#{name}.COM"), name
    end
  end

  test "DOS/4GW, which REXX needs and only bwBASIC brings, is also on the PATH" do
    files = BuildDos.our_files(Map.put(drive(), "DEVEL/BWBASIC/DOS4GW.EXE", "4GW"), "LAUNCH")

    assert files["FDOS/BIN/DOS4GW.EXE"] == "4GW"
  end

  test "a launcher whose program is not on the drive fails the build" do
    error =
      assert_raise RuntimeError, fn ->
        BuildDos.our_files(Map.delete(drive(), "DEVEL/FBC/FBC.EXE"), "LAUNCH")
      end

    assert error.message =~ "DEVEL/FBC/FBC.EXE"
  end

  test "the compilers that call their own tools find them: DJGPP and Free Pascal on the PATH" do
    auto = BuildDos.our_files(drive(), "LAUNCH")["FDAUTO.BAT"]

    assert auto =~
             "SET PATH=C:\\FDOS\\BIN;C:\\FDOS\\LINKS;C:\\DEVEL\\DJGPP\\BIN;C:\\DEVEL\\FPC\\BIN\\GO32V2"

    assert auto =~ "SET DJGPP=C:\\DEVEL\\DJGPP\\DJGPP.ENV"
    assert auto =~ "SET EUDIR=C:\\DEVEL\\EUPHORIA"
  end

  test "our own commands (GEM, ...) are in the links folder, on the PATH, in DOS line endings" do
    gem = BuildDos.our_files(drive(), "LAUNCH")["FDOS/LINKS/GEM.BAT"]

    assert gem =~ "SWSUBST O: C:\\OPENGEM"
    assert gem =~ "CALL GEM.BAT"
    assert gem =~ "SWSUBST O: /D"
    assert gem =~ "\r\n"
  end

  test "every game starts by its name from anywhere: CD to its folder, run it, come back" do
    files = BuildDos.our_files(drive(), "LAUNCH")

    for %{id: id, dir: dir, exe: exe} <- BuildDos.games() do
      launcher = files["FDOS/LINKS/#{String.upcase(id)}.BAT"]
      assert launcher, id
      assert launcher =~ "CD \\GAMES\\#{dir}\r\n", id
      assert launcher =~ "#{Path.rootname(exe)} %1", id
    end

    assert files["FDOS/LINKS/NETHACK.BAT"] =~ "C:\r\nCD \\GAMES\\NETHACK"
  end

  test "a game whose program is not on the drive fails the build" do
    assert_raise RuntimeError, ~r/NETHACK/, fn ->
      BuildDos.our_files(Map.delete(drive(), "GAMES/NETHACK/NETHACK.EXE"), "LAUNCH")
    end
  end

  test "GAMES lists every game with its title and the command that starts it" do
    files = BuildDos.our_files(drive(), "LAUNCH")
    list = files["RHC/GAMES.TXT"]

    for %{id: id, title: title} <- BuildDos.games() do
      assert list =~ String.upcase(id), id
      assert list =~ title, id
    end

    assert files["FDOS/LINKS/GAMES.BAT"] =~ "C:\\RHC\\GAMES.TXT"
  end

  test "MENU opens PGME, the program launcher, with FreeDOS's own menus" do
    assert BuildDos.our_files(drive(), "LAUNCH")["FDOS/LINKS/MENU.BAT"] =~ "PGM"
  end

  test "a launcher pointing at a file that is not on the drive fails the build" do
    files = %{
      "APPS/MINED/MINED.EXE" => "MZ",
      "FDOS/LINKS/MINED.COM" => "LAUNCHC:\\APPS\\MINED\\MINED.EXE\0",
      "FDOS/LINKS/VIM.COM" => "LAUNCHC:\\EDIT\\VIM\\VIM.EXE\0"
    }

    error = assert_raise RuntimeError, fn -> BuildDos.check_launchers!(files, "LAUNCH") end
    assert error.message =~ "VIM.COM"
    assert error.message =~ "C:\\EDIT\\VIM\\VIM.EXE"
    refute error.message =~ "MINED"

    assert :ok = BuildDos.check_launchers!(Map.delete(files, "FDOS/LINKS/VIM.COM"), "LAUNCH")
  end

  test "the kernel and the shell are also at the root, where the boot looks for them" do
    files = BuildDos.our_files(drive(), "LAUNCH")

    assert files["KERNEL.SYS"] == "kernel"
    assert files["COMMAND.COM"] == "shell"
  end
end
