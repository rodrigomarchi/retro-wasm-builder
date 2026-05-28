defmodule Mix.Tasks.Arcade.BuildScummvmSoltys do
  @shortdoc "Build Soltys for the Solo Arcade (ScummVM engine)"

  @moduledoc """
  Downloads Soltys game data and sets it up in the shared ScummVM engine directory.

  If the ScummVM engine has not been compiled yet, this task will build it first.

  ## Usage

      mix arcade.build_scummvm_soltys

  ## Output

  Game data is placed in the shared ScummVM directory:

      priv/static/arcade/scummvm/games/soltys/
      ├── soltys.dat       # Main game data
      ├── soltys.bmp       # Graphics
      ├── soltys.spr       # Sprites
      └── index.json       # HTTP filesystem manifest

  The game is launched via URL fragment:

      /arcade/scummvm/index.html#-p /data/games/soltys/ soltys
  """

  use Mix.Task

  alias Mix.Tasks.Arcade.{BuildScummvmEngine, HttpIndex}
  alias Mix.Tasks.Arcade.GameData.ScummvmSoltys

  @dialyzer [:no_undefined_callbacks]

  @arcade_dir "apps/retro_hex_chat_web/priv/static/arcade"

  @impl true
  def run(_args) do
    IO.puts("═══ Building Soltys (ScummVM) ═══\n")

    arcade_dir = Path.expand(@arcade_dir)
    engine_dir = Path.join(arcade_dir, "scummvm")

    # Ensure ScummVM engine is compiled
    unless BuildScummvmEngine.engine_built?(engine_dir) do
      IO.puts("── ScummVM Engine ──")
      BuildScummvmEngine.build(engine_dir)
    end

    # Download game data to a temp directory, then copy to final location
    IO.puts("\n── Soltys ──")

    tmpdir =
      Path.join(System.tmp_dir!(), "scummvm_soltys_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)
      ScummvmSoltys.download(tmpdir)

      # Copy game data to shared engine directory
      games_soltys_dir = Path.join([engine_dir, "games", "soltys"])
      File.mkdir_p!(games_soltys_dir)

      copy_game_data!(tmpdir, games_soltys_dir)

      # Generate index.json for HTTP filesystem
      HttpIndex.generate(games_soltys_dir)
      IO.puts("    games/soltys/index.json generated")

      # Regenerate parent games/ index.json
      HttpIndex.generate(Path.join(engine_dir, "games"))
    after
      File.rm_rf!(tmpdir)
    end

    IO.puts("\n═══ Soltys build complete ═══")
    IO.puts("  Launch URL: /arcade/scummvm/index.html#-p /data/games/soltys/ soltys")
  end

  defp copy_game_data!(src_dir, dest_dir) do
    src_dir
    |> File.ls!()
    |> Enum.each(&copy_if_regular(src_dir, dest_dir, &1))
  end

  defp copy_if_regular(src_dir, dest_dir, entry) do
    src = Path.join(src_dir, entry)

    if File.regular?(src) do
      File.cp!(src, Path.join(dest_dir, entry))
    end
  end
end
