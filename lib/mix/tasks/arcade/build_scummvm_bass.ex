defmodule Mix.Tasks.Arcade.BuildScummvmBass do
  @shortdoc "Build Beneath a Steel Sky for the Solo Arcade (ScummVM engine)"

  @moduledoc """
  Downloads Beneath a Steel Sky CD game data and sets it up in the shared
  ScummVM engine directory.

  If the ScummVM engine has not been compiled yet, this task will build it first.

  ## Usage

      mix arcade.build_scummvm_bass

  ## Output

  Game data is placed in the shared ScummVM directory:

      priv/static/arcade/scummvm/games/bass/
      ├── SKY.DNR          # Data file index
      ├── SKY.DSK          # Main data file (~65 MB, includes speech)
      └── index.json       # HTTP filesystem manifest

  The game is launched via URL fragment:

      /arcade/scummvm/index.html#-p /data/games/bass/ sky
  """

  use Mix.Task

  alias Mix.Tasks.Arcade.{BuildScummvmEngine, HttpIndex}
  alias Mix.Tasks.Arcade.GameData.ScummvmBass

  @dialyzer [:no_undefined_callbacks]

  @arcade_dir "apps/retro_hex_chat_web/priv/static/arcade"

  @impl true
  def run(_args) do
    IO.puts("═══ Building Beneath a Steel Sky (ScummVM) ═══\n")

    arcade_dir = Path.expand(@arcade_dir)
    engine_dir = Path.join(arcade_dir, "scummvm")

    # Ensure ScummVM engine is compiled
    unless BuildScummvmEngine.engine_built?(engine_dir) do
      IO.puts("── ScummVM Engine ──")
      BuildScummvmEngine.build(engine_dir)
    end

    # Download game data to a temp directory, then copy to final location
    IO.puts("\n── Beneath a Steel Sky ──")

    tmpdir = Path.join(System.tmp_dir!(), "scummvm_bass_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)
      ScummvmBass.download(tmpdir)

      # Copy game data to shared engine directory
      games_bass_dir = Path.join([engine_dir, "games", "bass"])
      File.mkdir_p!(games_bass_dir)

      copy_game_data!(tmpdir, games_bass_dir)

      # Generate index.json for HTTP filesystem
      HttpIndex.generate(games_bass_dir)
      IO.puts("    games/bass/index.json generated")

      # Regenerate parent games/ index.json
      HttpIndex.generate(Path.join(engine_dir, "games"))
    after
      File.rm_rf!(tmpdir)
    end

    IO.puts("\n═══ Beneath a Steel Sky build complete ═══")
    IO.puts("  Launch URL: /arcade/scummvm/index.html#-p /data/games/bass/ sky")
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
