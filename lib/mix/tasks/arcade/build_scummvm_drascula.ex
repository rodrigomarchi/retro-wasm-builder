defmodule Mix.Tasks.Arcade.BuildScummvmDrascula do
  @shortdoc "Build Drascula: The Vampire Strikes Back for the Solo Arcade (ScummVM engine)"

  @moduledoc """
  Downloads Drascula game data (base game + MP3 audio) and sets it up in the
  shared ScummVM engine directory.

  If the ScummVM engine has not been compiled yet, this task will build it first.

  ## Usage

      mix arcade.build_scummvm_drascula

  ## Output

  Game data is placed in the shared ScummVM directory:

      priv/static/arcade/scummvm/games/drascula/
      ├── packet.001       # Main game data file
      ├── drascula.dat     # Engine data (copied from shared data/)
      ├── track*.mp3       # Voice audio files
      └── index.json       # HTTP filesystem manifest

  The game is launched via URL fragment:

      /arcade/scummvm/index.html#-p /data/games/drascula/ drascula
  """

  use Mix.Task

  alias Mix.Tasks.Arcade.{BuildScummvmEngine, HttpIndex}
  alias Mix.Tasks.Arcade.GameData.ScummvmDrascula

  @dialyzer [:no_undefined_callbacks]

  @arcade_dir "apps/retro_hex_chat_web/priv/static/arcade"

  @impl true
  def run(_args) do
    IO.puts("═══ Building Drascula: The Vampire Strikes Back (ScummVM) ═══\n")

    arcade_dir = Path.expand(@arcade_dir)
    engine_dir = Path.join(arcade_dir, "scummvm")

    # Ensure ScummVM engine is compiled
    unless BuildScummvmEngine.engine_built?(engine_dir) do
      IO.puts("── ScummVM Engine ──")
      BuildScummvmEngine.build(engine_dir)
    end

    # Download game data to a temp directory, then copy to final location
    IO.puts("\n── Drascula: The Vampire Strikes Back ──")

    tmpdir =
      Path.join(System.tmp_dir!(), "scummvm_drascula_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)
      ScummvmDrascula.download(tmpdir)

      # Copy game data to shared engine directory
      games_drascula_dir = Path.join([engine_dir, "games", "drascula"])
      File.mkdir_p!(games_drascula_dir)

      copy_game_data!(tmpdir, games_drascula_dir)

      # Copy engine data file (drascula.dat) — ScummVM needs it in the game directory
      copy_engine_data!(engine_dir, games_drascula_dir, "drascula.dat")

      # Generate index.json for HTTP filesystem
      HttpIndex.generate(games_drascula_dir)
      IO.puts("    games/drascula/index.json generated")

      # Regenerate parent games/ index.json
      HttpIndex.generate(Path.join(engine_dir, "games"))
    after
      File.rm_rf!(tmpdir)
    end

    IO.puts("\n═══ Drascula build complete ═══")
    IO.puts("  Launch URL: /arcade/scummvm/index.html#-p /data/games/drascula/ drascula")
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

  defp copy_engine_data!(engine_dir, game_dir, filename) do
    src = Path.join([engine_dir, "data", filename])

    if File.exists?(src) do
      File.cp!(src, Path.join(game_dir, filename))
      IO.puts("    #{filename} copied from engine data")
    else
      IO.puts("    WARNING: #{filename} not found in engine data/")
    end
  end
end
