defmodule Mix.Tasks.Arcade.Build do
  @shortdoc "Build all arcade game engines and package game data"

  @moduledoc """
  Orchestrates the full arcade build: compiles WASM engines, downloads game data,
  and packages each game into its own directory.

  ## Architecture

  Each game gets its own directory under `priv/static/arcade/{game_id}/` containing:
  - `index.html` — HTML shell
  - `index.js` — Emscripten glue + data loader
  - `index.wasm` — Compiled engine
  - `game.data` — Preloaded filesystem (only that game's data)

  ## Build Flow

  1. Compile DOOM engine (Dwasm) → temp dir
  2. Compile Quake engines: Qwasm (Quake shareware) and FTEQW (LibreQuake)
  3. Compile Quake II engine (Qwasm2) with game data embedded
  4. Compile Wolf3D engine (ECWolf-JS) → temp dir
  5. Download Xash3D engine (pre-compiled WASM from npm) + Half-Life data
  6. Download game data for each game
  7. Package each game: engine + game data → per-game directory
  8. Add the on-screen touch pad to every game's index.html (`mix arcade.touch_pad`)
  9. Write each game's licence and credits file (`mix arcade.licenses`)
  10. Write a gzip copy beside every file worth it (`mix arcade.compress`)

  ## Usage

      mix arcade.build                    # Build everything
      mix arcade.build --skip-engines     # Only download data + package (engines must exist)
      mix arcade.build --only doom        # Only DOOM engine games
      mix arcade.build --only quake       # Only Quake I games (Qwasm + FTEQW)
      mix arcade.build --only quake2      # Only Quake II engine games
      mix arcade.build --only wolf3d      # Only Wolf3D engine games
      mix arcade.build --only halflife    # Only Half-Life engine games
      mix arcade.build --only scummvm     # Only ScummVM engine games
      mix arcade.build --only dos         # Only the DOS Prompt (FreeDOS on v86)
      mix arcade.build --only reactos     # Only the ReactOS PC (ReactOS on v86)
      mix arcade.build --only kolibrios   # Only the KolibriOS PC (KolibriOS on v86)
      mix arcade.build --only riscos      # Only the RISC OS PC (RISC OS 5 on RPCEmu-WASM)
      mix arcade.build --only atarist     # Only the Atari ST PC (EmuTOS on EstyJS)
      mix arcade.build --only dsl         # Only the DSL PC (Damn Small Linux on v86)
      mix arcade.build --only pdp11       # Only the PDP-11 PC (Unix V5 and 2.11BSD)
  """

  use Mix.Task

  alias Mix.Tasks.Arcade.{
    BuildAtarist,
    BuildDsl,
    BuildPdp11,
    BuildDoomEngine,
    BuildDos,
    BuildKolibrios,
    BuildReactos,
    BuildRiscos,
    BuildFteEngine,
    BuildGame,
    BuildQuake2Engine,
    BuildQuakeEngine,
    BuildScummvmEngine,
    BuildWolf3dEngine,
    BuildXashEngine,
    Compress,
    HttpIndex,
    Licenses,
    TouchPad
  }

  alias Mix.Tasks.Arcade.GameData.{
    ChexQuest,
    DoomShareware,
    Freedm,
    Freedoom,
    Hacx,
    HalfLifeUplink,
    LibreQuake,
    Quake2Demo,
    QuakeShareware,
    Rekkr,
    ScummvmBass,
    ScummvmDrascula,
    ScummvmDreamweb,
    ScummvmFotaq,
    ScummvmLure,
    ScummvmSoltys,
    Wolf3dShareware
  }

  @dialyzer [:no_undefined_callbacks]

  @arcade_dir "priv/static/arcade"

  @doom_games [
    %{id: "doom_shareware", data_module: DoomShareware, type: :wad, iwad: "doom1.wad"},
    %{id: "freedoom1", data_module: Freedoom, type: :wad, iwad: "freedoom1.wad"},
    %{id: "freedoom2", data_module: Freedoom, type: :wad, iwad: "freedoom2.wad"},
    %{id: "freedm", data_module: Freedm, type: :wad, iwad: "freedm.wad", args: Freedm.args()},
    %{id: "chex_quest", data_module: ChexQuest, type: :wad, iwad: "chex.wad"},
    %{id: "hacx", data_module: Hacx, type: :wad, iwad: "hacx.wad"},
    %{id: "rekkr", data_module: Rekkr, type: :wad, iwad: "rekkrsa.wad"}
  ]

  @quake_games [
    %{id: "quake_shareware", data_module: QuakeShareware, type: :dir}
  ]

  # Games on FTEQW, the limit-removing Quake engine: LibreQuake's maps are
  # past Qwasm's vanilla limits.
  @fte_games [
    %{
      id: "librequake",
      data_module: LibreQuake,
      args: LibreQuake.args(),
      extra_files: %{"id1/rhc_web.cfg" => LibreQuake.web_cfg()}
    }
  ]

  @quake2_games [
    %{id: "quake2_shareware", data_module: Quake2Demo}
  ]

  @wolf3d_games [
    %{id: "wolfenstein_3d", data_module: Wolf3dShareware}
  ]

  @halflife_games [
    %{id: "halflife_uplink", data_module: HalfLifeUplink}
  ]

  # engine_data_files: files from data/ that must be copied into the game directory
  # (ScummVM HTTPFS can't resolve engine data files from the shared data/ path)
  @scummvm_games [
    %{
      id: "scummvm_bass",
      data_module: ScummvmBass,
      game_dir: "bass",
      game_id: "sky",
      engine_data_files: []
    },
    %{
      id: "scummvm_drascula",
      data_module: ScummvmDrascula,
      game_dir: "drascula",
      game_id: "drascula",
      engine_data_files: ["drascula.dat"]
    },
    %{
      id: "scummvm_dreamweb",
      data_module: ScummvmDreamweb,
      game_dir: "dreamweb",
      game_id: "dreamweb",
      engine_data_files: []
    },
    %{
      id: "scummvm_fotaq",
      data_module: ScummvmFotaq,
      game_dir: "fotaq",
      game_id: "queen",
      engine_data_files: []
    },
    %{
      id: "scummvm_lure",
      data_module: ScummvmLure,
      game_dir: "lure",
      game_id: "lure",
      engine_data_files: ["lure.dat"]
    },
    %{
      id: "scummvm_soltys",
      data_module: ScummvmSoltys,
      game_dir: "soltys",
      game_id: "soltys",
      engine_data_files: []
    }
  ]

  @impl true
  def run(args) do
    skip_engines = "--skip-engines" in args
    only = parse_only(args)

    IO.puts("═══ Building Arcade Games ═══\n")

    arcade_dir = Path.expand(@arcade_dir)
    File.mkdir_p!(arcade_dir)

    # Clean old monolithic directories
    clean_legacy_dirs(arcade_dir)

    tmpdir = Path.join(System.tmp_dir!(), "arcade_build_#{System.unique_integer([:positive])}")
    File.mkdir_p!(tmpdir)
    wads_dir = Path.join(tmpdir, "wads")
    File.mkdir_p!(wads_dir)

    try do
      build_selected_engines(only, skip_engines, tmpdir, wads_dir, arcade_dir)

      IO.puts("\n── Touch pad ──")
      TouchPad.install_all(arcade_dir)

      IO.puts("\n── Licences ──")
      Licenses.write_all(arcade_dir)

      IO.puts("\n── Gzip copies ──")
      Compress.compress_all(arcade_dir)
    after
      IO.puts("\n  Cleaning up temp directory...")
      File.rm_rf!(tmpdir)
    end

    IO.puts("\n═══ Arcade build complete ═══")
    print_summary(arcade_dir)
  end

  # credo:disable-for-next-line Credo.Check.Refactor.CyclomaticComplexity
  defp build_selected_engines(only, skip_engines, tmpdir, wads_dir, arcade_dir) do
    if only in [nil, :doom] do
      doom_engine_dir = Path.join(tmpdir, "doom_engine")

      if skip_engines do
        IO.puts("── Skipping DOOM engine build ──")
        copy_existing_engine(arcade_dir, doom_engine_dir, "doom_shareware")
      else
        IO.puts("── DOOM Engine ──")
        BuildDoomEngine.build(doom_engine_dir)
      end

      IO.puts("\n── DOOM Games ──")
      build_doom_games(doom_engine_dir, wads_dir, arcade_dir)
    end

    if only in [nil, :quake] do
      quake_engine_dir = Path.join(tmpdir, "quake_engine")

      if skip_engines do
        IO.puts("\n── Skipping Quake engine build ──")
        copy_existing_engine(arcade_dir, quake_engine_dir, "quake_shareware")
      else
        IO.puts("\n── Quake Engine ──")
        BuildQuakeEngine.build(quake_engine_dir)
      end

      IO.puts("\n── Quake Games ──")
      build_quake_games(quake_engine_dir, wads_dir, arcade_dir)

      build_fte_games(tmpdir, wads_dir, arcade_dir, skip_engines)
    end

    if only in [nil, :quake2] do
      IO.puts("\n── Quake II Games ──")
      build_quake2_games(wads_dir, arcade_dir, skip_engines)
    end

    if only in [nil, :wolf3d] do
      IO.puts("\n── Wolf3D Games ──")
      build_wolf3d_games(wads_dir, arcade_dir, skip_engines)
    end

    if only in [nil, :halflife] do
      IO.puts("\n── Half-Life Games ──")
      build_halflife_games(wads_dir, arcade_dir, skip_engines)
    end

    if only in [nil, :scummvm] do
      IO.puts("\n── ScummVM Games ──")
      build_scummvm_games(wads_dir, arcade_dir, skip_engines)
    end

    if only in [nil, :dos] do
      IO.puts("\n── DOS Prompt (FreeDOS on v86) ──")
      BuildDos.build(arcade_dir)
    end

    if only in [nil, :reactos] do
      IO.puts("\n── ReactOS PC (ReactOS on v86) ──")
      BuildReactos.build(arcade_dir)
    end

    if only in [nil, :kolibrios] do
      IO.puts("\n── KolibriOS PC (KolibriOS on v86) ──")
      BuildKolibrios.build(arcade_dir)
    end

    if only in [nil, :riscos] do
      IO.puts("\n── RISC OS PC (RISC OS 5 on RPCEmu-WASM) ──")
      BuildRiscos.build(arcade_dir)
    end

    if only in [nil, :atarist] do
      IO.puts("\n── Atari ST PC (EmuTOS on EstyJS) ──")
      BuildAtarist.build(arcade_dir)
    end

    if only in [nil, :dsl] do
      IO.puts("\n── DSL PC (Damn Small Linux on v86) ──")
      BuildDsl.build(arcade_dir)
    end

    if only in [nil, :pdp11] do
      IO.puts("\n── PDP-11 PC (Unix V5 and 2.11BSD) ──")
      BuildPdp11.build(arcade_dir)
    end
  end

  defp build_doom_games(engine_dir, wads_dir, arcade_dir) do
    prboomx = Path.join(engine_dir, "prboomx.wad")

    unless File.exists?(prboomx) do
      raise "prboomx.wad not found in engine dir — engine build required"
    end

    # Download all WADs (some modules share downloads, e.g. Freedoom)
    downloaded = MapSet.new()

    downloaded =
      Enum.reduce(@doom_games, downloaded, fn game, acc ->
        mod = game.data_module

        unless MapSet.member?(acc, mod) do
          IO.puts("  Downloading #{inspect(mod)}...")
          mod.download(wads_dir)
        end

        MapSet.put(acc, mod)
      end)

    _ = downloaded

    # Package each game
    for game <- @doom_games do
      IO.puts("  Packaging #{game.id}...")
      game_fs_dir = Path.join(wads_dir, "fs_#{game.id}")
      File.mkdir_p!(game_fs_dir)

      # Each DOOM game needs prboomx.wad + its specific IWAD
      File.cp!(prboomx, Path.join(game_fs_dir, "prboomx.wad"))
      iwad_src = Path.join(wads_dir, game.iwad)

      unless File.exists?(iwad_src) do
        raise "#{game.iwad} not found — download may have failed"
      end

      File.cp!(iwad_src, Path.join(game_fs_dir, game.iwad))

      output_dir = Path.join(arcade_dir, game.id)
      BuildGame.package(engine_dir, game_fs_dir, output_dir, args: Map.get(game, :args))
    end
  end

  defp build_quake_games(engine_dir, data_dir, arcade_dir) do
    for game <- @quake_games do
      IO.puts("  Downloading #{game.id} data...")
      game_data_dir = Path.join(data_dir, "quake_#{game.id}")
      File.mkdir_p!(game_data_dir)
      game.data_module.download(game_data_dir)

      IO.puts("  Packaging #{game.id}...")
      output_dir = Path.join(arcade_dir, game.id)
      BuildGame.package(engine_dir, game_data_dir, output_dir, args: Map.get(game, :args))
    end
  end

  defp build_fte_games(tmpdir, data_dir, arcade_dir, skip_engines) do
    if skip_engines and Enum.all?(@fte_games, &File.dir?(Path.join(arcade_dir, &1.id))) do
      IO.puts("\n── FTEQW games already built, skipping ──")
    else
      fte_engine_dir = Path.join(tmpdir, "fte_engine")
      IO.puts("\n── FTEQW Engine ──")
      BuildFteEngine.build(fte_engine_dir)

      IO.puts("\n── FTEQW Games ──")

      for game <- @fte_games do
        IO.puts("  Downloading #{game.id} data...")
        game_data_dir = Path.join(data_dir, "fte_#{game.id}")
        File.mkdir_p!(game_data_dir)
        game.data_module.download(game_data_dir)

        IO.puts("  Packaging #{game.id}...")

        BuildFteEngine.package(fte_engine_dir, game_data_dir, Path.join(arcade_dir, game.id),
          args: game.args,
          extra_files: game.extra_files
        )
      end
    end
  end

  defp build_quake2_games(data_dir, arcade_dir, skip_engines) do
    # Qwasm2 embeds game data during the build step (like ECWolf-JS/Xash3D pattern).
    for game <- @quake2_games do
      output_dir = Path.join(arcade_dir, game.id)

      if skip_engines and File.dir?(output_dir) do
        IO.puts("  #{game.id} — already built, skipping")
      else
        IO.puts("  Downloading #{game.id} data...")
        game_data_dir = Path.join(data_dir, "quake2_#{game.id}")
        File.mkdir_p!(game_data_dir)
        game.data_module.download(game_data_dir)

        IO.puts("  Building + packaging #{game.id}...")
        BuildQuake2Engine.build(output_dir, game_data_dir)
      end
    end
  end

  defp build_wolf3d_games(data_dir, arcade_dir, skip_engines) do
    # ECWolf-JS embeds game data during the link step, so engine + data
    # are compiled together (unlike Dwasm/Qwasm which separate them).
    for game <- @wolf3d_games do
      output_dir = Path.join(arcade_dir, game.id)

      if skip_engines and File.dir?(output_dir) do
        IO.puts("  #{game.id} — already built, skipping")
      else
        IO.puts("  Downloading #{game.id} data...")
        game_data_dir = Path.join(data_dir, "wolf3d_#{game.id}")
        File.mkdir_p!(game_data_dir)
        game.data_module.download(game_data_dir)

        IO.puts("  Building + packaging #{game.id}...")
        BuildWolf3dEngine.build(output_dir, game_data_dir)
      end
    end
  end

  defp build_halflife_games(data_dir, arcade_dir, skip_engines) do
    # Xash3D uses pre-compiled WASM from npm packages, bundled with game data
    # and a custom HTML shell (like ECWolf-JS pattern).
    for game <- @halflife_games do
      output_dir = Path.join(arcade_dir, game.id)

      if skip_engines and File.dir?(output_dir) do
        IO.puts("  #{game.id} — already built, skipping")
      else
        IO.puts("  Downloading #{game.id} data...")
        game_data_dir = Path.join(data_dir, "xash_#{game.id}")
        File.mkdir_p!(game_data_dir)
        game.data_module.download(game_data_dir)

        IO.puts("  Building + packaging #{game.id}...")
        BuildXashEngine.build(output_dir, game_data_dir)
      end
    end
  end

  defp build_scummvm_games(data_dir, arcade_dir, skip_engines) do
    # ScummVM uses a shared engine with HTTP filesystem (Pattern D).
    # All games share one engine directory: priv/static/arcade/scummvm/
    # Game data goes in: priv/static/arcade/scummvm/games/{game_dir}/
    engine_dir = Path.join(arcade_dir, "scummvm")

    if skip_engines and BuildScummvmEngine.engine_built?(engine_dir) do
      IO.puts("  ScummVM engine — already built, skipping")
    else
      IO.puts("  Building ScummVM engine...")
      BuildScummvmEngine.build(engine_dir)
    end

    for game <- @scummvm_games do
      game_dest = Path.join([engine_dir, "games", game.game_dir])

      IO.puts("  Downloading #{game.id} data...")
      game_data_dir = Path.join(data_dir, "scummvm_#{game.id}")
      File.mkdir_p!(game_data_dir)
      game.data_module.download(game_data_dir)

      IO.puts("  Installing #{game.id} game data...")
      File.mkdir_p!(game_dest)
      copy_regular_files!(game_data_dir, game_dest)

      # Copy engine data files that must live in the game directory
      copy_engine_data_files!(engine_dir, game_dest, Map.get(game, :engine_data_files, []))

      # Generate index.json for HTTP filesystem (recursive for games with subdirs)
      HttpIndex.generate_recursive(game_dest)
    end

    # Regenerate parent games/ index.json
    games_dir = Path.join(engine_dir, "games")

    if File.dir?(games_dir) do
      HttpIndex.generate(games_dir)
    end
  end

  defp copy_regular_files!(src_dir, dest_dir) do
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
          copy_regular_files!(src, dest)

        true ->
          :ok
      end
    end)
  end

  defp copy_engine_data_files!(_engine_dir, _game_dest, []), do: :ok

  defp copy_engine_data_files!(engine_dir, game_dest, files) do
    Enum.each(files, fn filename ->
      src = Path.join([engine_dir, "data", filename])

      if File.exists?(src) do
        File.cp!(src, Path.join(game_dest, filename))
        IO.puts("    #{filename} copied from engine data")
      end
    end)
  end

  defp copy_existing_engine(arcade_dir, engine_dir, reference_game) do
    File.mkdir_p!(engine_dir)
    ref_dir = Path.join(arcade_dir, reference_game)

    # index.data is the engine's own package (Dwasm's wasm/fs); the game's is game.data
    for file <- ["index.html", "index.js", "index.wasm", "index.data"] do
      src = Path.join(ref_dir, file)

      if File.exists?(src) do
        File.cp!(src, Path.join(engine_dir, file))
      end
    end

    # For DOOM, also copy prboomx.wad if available
    prboomx = Path.join(ref_dir, "prboomx.wad")

    if File.exists?(prboomx) do
      File.cp!(prboomx, Path.join(engine_dir, "prboomx.wad"))
    end
  end

  defp clean_legacy_dirs(arcade_dir) do
    for legacy <- ["doom", "quake"] do
      dir = Path.join(arcade_dir, legacy)

      if File.dir?(dir) do
        IO.puts("  Removing legacy directory: #{legacy}/")
        File.rm_rf!(dir)
      end
    end
  end

  defp parse_only(args) do
    case Enum.find_index(args, &(&1 == "--only")) do
      nil -> nil
      idx -> args |> Enum.at(idx + 1, "") |> String.to_atom()
    end
  end

  defp print_summary(arcade_dir) do
    IO.puts("\nArcade build summary:")
    IO.puts("  Output: #{arcade_dir}\n")

    case File.ls(arcade_dir) do
      {:ok, entries} ->
        entries
        |> Enum.sort()
        |> Enum.filter(&File.dir?(Path.join(arcade_dir, &1)))
        |> Enum.each(&print_game_summary(arcade_dir, &1))

      {:error, _} ->
        IO.puts("  (directory is empty)")
    end
  end

  defp print_game_summary(arcade_dir, entry) do
    # The game's data file: game.data (DOOM/Quake packages), index.data
    # (Quake II), ecwolf.data (Wolf3D), valve.zip (Half-Life), scummvm.wasm
    # (ScummVM shared engine), id1/pak0.pak (FTEQW games fetch their files)
    found =
      Enum.find(
        [
          "game.data",
          "index.data",
          "ecwolf.data",
          "valve.zip",
          "scummvm.wasm",
          "id1/pak0.pak",
          "rpcemu-interpreter.data"
        ],
        &File.exists?(Path.join([arcade_dir, entry, &1]))
      )

    # A PC's data is its disk: a hard disk split into parts beside disk.json
    # (DOS) or machine.json (ReactOS), or a floppy named in machine.json
    # (KolibriOS), floppies (the Atari ST's) a CD (DSL) or disks in media/ (the PDP-11); RISC OS's is its emulator's
    # data file.
    disk =
      Enum.find(
        [
          Path.join([arcade_dir, entry, "disk.json"]),
          Path.join([arcade_dir, entry, "machine.json"])
        ],
        Path.join([arcade_dir, entry, "disk.json"]),
        &File.exists?/1
      )

    {label, size} =
      cond do
        found -> {found, format_size(File.stat!(Path.join([arcade_dir, entry, found])).size)}
        File.exists?(disk) -> {"disk parts", format_size(disk_parts_size(Path.dirname(disk)))}
        true -> {"data", "missing"}
      end

    IO.puts("  #{String.pad_trailing(entry, 20)} #{label}: #{size}")
  end

  defp disk_parts_size(game_dir) do
    ["disk-*/*.zst", "kolibri-*.img", "*-????????.st", "dsl-*.iso", "media/*.dsk"]
    |> Enum.flat_map(&Path.wildcard(Path.join(game_dir, &1)))
    |> Enum.reduce(0, &(File.stat!(&1).size + &2))
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
