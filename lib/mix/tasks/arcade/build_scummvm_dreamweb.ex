defmodule Mix.Tasks.Arcade.BuildScummvmDreamweb do
  @shortdoc "Build Dreamweb for the Solo Arcade (ScummVM engine)"

  @moduledoc """
  Downloads Dreamweb CD game data and sets it up in the shared ScummVM engine directory.

  If the ScummVM engine has not been compiled yet, this task will build it first.

  ## Usage

      mix arcade.build_scummvm_dreamweb

  ## Output

  Game data is placed in the shared ScummVM directory:

      priv/static/arcade/scummvm/games/dreamweb/
      ├── dreamweb.r00       # Main game data
      ├── dreamweb.r02       # Additional game data
      ├── dreamweb.exe       # Original executable (resource data)
      ├── speech/            # Voice acting (raw PCM files)
      │   └── *.raw
      └── index.json         # HTTP filesystem manifest

  The game is launched via URL fragment:

      /arcade/scummvm/index.html#-p /data/games/dreamweb/ dreamweb
  """

  use Mix.Task

  alias Mix.Tasks.Arcade.{BuildScummvmEngine, HttpIndex}
  alias Mix.Tasks.Arcade.GameData.ScummvmDreamweb

  @dialyzer [:no_undefined_callbacks]

  @arcade_dir "apps/retro_hex_chat_web/priv/static/arcade"

  @impl true
  def run(_args) do
    IO.puts("═══ Building Dreamweb (ScummVM) ═══\n")

    arcade_dir = Path.expand(@arcade_dir)
    engine_dir = Path.join(arcade_dir, "scummvm")

    # Ensure ScummVM engine is compiled
    unless BuildScummvmEngine.engine_built?(engine_dir) do
      IO.puts("── ScummVM Engine ──")
      BuildScummvmEngine.build(engine_dir)
    end

    # Download game data to a temp directory, then copy to final location
    IO.puts("\n── Dreamweb ──")

    tmpdir =
      Path.join(System.tmp_dir!(), "scummvm_dreamweb_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)
      ScummvmDreamweb.download(tmpdir)

      # Copy game data to shared engine directory (recursive for SPEECH/)
      games_dreamweb_dir = Path.join([engine_dir, "games", "dreamweb"])
      File.mkdir_p!(games_dreamweb_dir)

      copy_game_data_recursive!(tmpdir, games_dreamweb_dir)

      # Generate index.json for HTTP filesystem (in every subdirectory too)
      HttpIndex.generate_recursive(games_dreamweb_dir)
      IO.puts("    games/dreamweb/index.json generated (recursive)")

      # Regenerate parent games/ index.json
      HttpIndex.generate(Path.join(engine_dir, "games"))
    after
      File.rm_rf!(tmpdir)
    end

    IO.puts("\n═══ Dreamweb build complete ═══")
    IO.puts("  Launch URL: /arcade/scummvm/index.html#-p /data/games/dreamweb/ dreamweb")
  end

  defp copy_game_data_recursive!(src_dir, dest_dir) do
    src_dir
    |> File.ls!()
    |> Enum.each(fn entry ->
      src = Path.join(src_dir, entry)
      dest = Path.join(dest_dir, entry)

      cond do
        File.regular?(src) ->
          File.cp!(src, dest)

        File.dir?(src) ->
          File.mkdir_p!(dest)
          copy_game_data_recursive!(src, dest)

        true ->
          :ok
      end
    end)
  end
end
