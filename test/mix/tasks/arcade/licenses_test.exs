defmodule Mix.Tasks.Arcade.LicensesTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Licenses

  @moduletag :tmp_dir

  defp texts(dir, games, engines) do
    for {name, text} <- games, do: write(Path.join([dir, "games", "#{name}.txt"]), text)
    for {name, text} <- engines, do: write(Path.join([dir, "engines", "#{name}.txt"]), text)
  end

  defp write(path, text) do
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, text)
  end

  test "a game's file is its data text, then each engine's, then the build", %{tmp_dir: dir} do
    texts(dir, [doom_shareware: "DOOM DATA"], dwasm: "DWASM GPL", gl4es: "GL4ES MIT")

    {:ok, text} = Licenses.assemble("doom_shareware", dir)

    positions =
      Enum.map(["DOOM DATA", "DWASM GPL", "GL4ES MIT", "retro-wasm-builder"], &position(text, &1))

    assert positions == Enum.sort(positions)
    assert Enum.all?(positions, &(&1 >= 0))
  end

  test "a game with no text of its own is skipped, not written empty", %{tmp_dir: dir} do
    texts(dir, [], dwasm: "DWASM GPL")
    assert Licenses.assemble("freedoom1", dir) == :no_text
  end

  test "a missing engine text fails the build instead of shipping without it", %{tmp_dir: dir} do
    texts(dir, [doom_shareware: "DOOM DATA"], dwasm: "DWASM GPL")
    assert_raise Mix.Error, ~r/gl4es/, fn -> Licenses.assemble("doom_shareware", dir) end
  end

  test "every game the touch pad knows has its parts listed" do
    games = Map.keys(Licenses.parts())
    assert "doom_shareware" in games
    assert Enum.all?(Licenses.parts(), fn {_game, parts} -> parts != [] end)
  end

  test "every game with a text has every engine text it needs" do
    dir = Path.expand("priv/licenses")

    for {game, _parts} <- Licenses.parts(),
        File.regular?(Path.join([dir, "games", "#{game}.txt"])) do
      assert {:ok, _} = Licenses.assemble(game, dir)
    end
  end

  test "the DOS PC's file is its own text, the generated list of packages, then v86 and SeaBIOS" do
    {:ok, text} =
      Licenses.assemble("freedos", Path.expand("priv/licenses"), ["THE FREEDOS PACKAGES ON C:"])

    positions =
      Enum.map(
        ["DOS PROMPT", "THE FREEDOS PACKAGES ON C:", "ENGINE: v86", "BIOS: SeaBIOS", "THIS PAGE"],
        &position(text, &1)
      )

    assert positions == Enum.sort(positions)
    assert Enum.all?(positions, &(&1 >= 0))
  end

  test "the DOS PC's file is not written without its generated list of packages", %{
    tmp_dir: dir
  } do
    assert_raise Mix.Error, ~r/make build.dos/, fn ->
      Licenses.write_all(dir, ["freedos"], Path.join(dir, "missing.txt"))
    end
  end

  test "v86 and SeaBIOS name the exact builds the DOS PC uses" do
    dir = Path.expand("priv/licenses/engines")
    v86 = File.read!(Path.join(dir, "v86.txt"))

    assert v86 =~ Mix.Tasks.Arcade.Dos.Engine.version()
    assert v86 =~ Mix.Tasks.Arcade.Dos.Engine.commit()
    assert v86 =~ Mix.Tasks.Arcade.Dos.Engine.integrity()
    assert File.read!(Path.join(dir, "seabios.txt")) =~ Mix.Tasks.Arcade.Dos.Seabios.commit()
  end

  test "every full licence text the DOS packages may be pointed at ships in texts/" do
    shipped = "priv/licenses/texts/*.txt" |> Path.wildcard() |> Enum.map(&Path.basename/1)

    for text <- Mix.Tasks.Arcade.Dos.Licenses.standard_texts() do
      assert text in shipped, text
    end
  end

  test "Drascula's file says its served data is a modified version, as its licence asks" do
    {:ok, text} = Licenses.assemble("scummvm_drascula", Path.expand("priv/licenses"))

    assert text =~ "THIS IS A MODIFIED VERSION"
    assert text =~ "4) You may modify the game as you wish."
  end

  test "the engines' licence texts name the very commits the build checks out" do
    dir = Path.expand("priv/licenses/engines")

    refs =
      Mix.Tasks.Arcade.BuildDoomEngine.refs()
      |> Map.merge(Mix.Tasks.Arcade.BuildFteEngine.refs())
      |> Map.merge(Mix.Tasks.Arcade.BuildWolf3dEngine.refs())
      |> Map.merge(Mix.Tasks.Arcade.BuildQuakeEngine.refs())
      |> Map.merge(Mix.Tasks.Arcade.BuildQuake2Engine.refs())
      |> Map.merge(Mix.Tasks.Arcade.BuildScummvmEngine.refs())

    for {part, ref} <- refs do
      assert File.read!(Path.join(dir, "#{part}.txt")) =~ ref
    end
  end

  test "every full licence text a file points to ships beside it" do
    dir = Path.expand("priv/licenses")
    shipped = dir |> Path.join("texts/*.txt") |> Path.wildcard() |> Enum.map(&Path.basename/1)

    for file <- Path.wildcard(Path.join(dir, "engines/*.txt")),
        [_, name] <-
          Regex.scan(~r/([A-Z][A-Za-z0-9.-]+\.txt), beside this file/, File.read!(file)) do
      assert name in shipped, "#{Path.basename(file)} points to #{name}, which is not in texts/"
    end
  end

  defp position(text, part) do
    case :binary.match(text, part) do
      {at, _} -> at
      :nomatch -> -1
    end
  end
end
