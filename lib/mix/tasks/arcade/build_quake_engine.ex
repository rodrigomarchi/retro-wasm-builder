defmodule Mix.Tasks.Arcade.BuildQuakeEngine do
  @moduledoc """
  Compiles the Qwasm (WinQuake/GLQuake 1.09 → WebAssembly) engine.

  Outputs engine artifacts to a specified directory:
  - index.html, index.js, index.wasm
  - preload/id1/*.cfg — Qwasm's own configs (WASD/arrow binds, mouse look),
    which `BuildGame` packs together with each game's data

  Qwasm is id's WinQuake/GLQuake 1.09 with an SDL2/WebAssembly layer, not a
  limit-removing port: BSP29 only and the stock limits (8192 leafs, 32767
  clipnodes, 256 models, 600 edicts).

  This module only builds the engine — game data downloading and per-game
  packaging are handled by GameData modules and BuildGame respectively.
  """

  @qwasm_repo "https://github.com/GMH-Code/Qwasm.git"
  @gl4es_repo "https://github.com/ptitSeb/gl4es.git"
  # The commits built: Qwasm's main of 2024-12-09, and the GL4ES the DOOM engine uses.
  @qwasm_ref "f56b5e71e4be8effede29bae1785a5306dcc0249"
  @gl4es_ref "8b1a3da5d2331d0f88b70be25963182d46eed857"

  @doc "The exact commits this engine is built from."
  @spec refs() :: %{String.t() => String.t()}
  def refs, do: %{"qwasm" => @qwasm_ref, "gl4es" => @gl4es_ref}

  @spec build(String.t()) :: :ok
  def build(engine_dir) do
    IO.puts("  Building Qwasm (WinQuake/GLQuake -> WASM)...")
    check_prerequisites!(["emcc", "git", "make"])

    File.mkdir_p!(engine_dir)
    tmpdir = Path.join(System.tmp_dir!(), "qwasm_build_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)

      # Clone Qwasm
      IO.puts("    Cloning Qwasm...")
      clone_at!(@qwasm_repo, @qwasm_ref, "qwasm", tmpdir)
      qwasm_dir = Path.join(tmpdir, "qwasm")
      winquake_dir = Path.join(qwasm_dir, "WinQuake")

      # Build GL4ES
      gl4es_dir = build_gl4es(tmpdir)

      # Build WASM
      IO.puts("    Building WASM engine (this may take a few minutes)...")

      cmd!(
        "make",
        [
          "-f",
          "Makefile.emscripten",
          "-j#{System.schedulers_online()}",
          "GL4ES_PATH=#{gl4es_dir}",
          "LDFLAGS=#{ldflags(gl4es_dir)}"
        ],
        cd: winquake_dir
      )

      copy_configs(Path.join(winquake_dir, "id1"), Path.join([engine_dir, "preload", "id1"]))

      for file <- ["index.html", "index.js", "index.wasm"] do
        src = Path.join(winquake_dir, file)

        if File.exists?(src) do
          File.cp!(src, Path.join(engine_dir, file))
          IO.puts("    #{file} (#{format_size(File.stat!(src).size)})")
        end
      end

      IO.puts("  Quake engine build complete.")
    after
      IO.puts("  Cleaning up temp directory...")
      File.rm_rf!(tmpdir)
    end

    :ok
  end

  # Makefile.emscripten's link flags without `--preload-file=id1`: Qwasm's
  # id1/*.cfg ship inside each game's package instead (preload/, packed by
  # BuildGame), so the page fetches a single package.
  # A command-line LDFLAGS replaces the Makefile's, including its GL4ES `+=`.
  defp ldflags(gl4es_dir) do
    Enum.join(
      [
        "-O3",
        "-sUSE_SDL=2",
        "-sINITIAL_MEMORY=64MB",
        "-sTOTAL_STACK=2MB",
        "-sALLOW_MEMORY_GROWTH",
        "-sFORCE_FILESYSTEM=1",
        "--shell-file shell.html",
        "-lidbfs.js",
        Path.join([gl4es_dir, "lib", "libGL.a"]),
        "-sFULL_ES2=1"
      ],
      " "
    )
  end

  defp copy_configs(src_dir, dest_dir) do
    File.mkdir_p!(dest_dir)

    for file <- File.ls!(src_dir), Path.extname(file) == ".cfg" do
      File.cp!(Path.join(src_dir, file), Path.join(dest_dir, file))
      IO.puts("    preload/id1/#{file}")
    end
  end

  # A shallow clone of exactly `ref`, never whatever the branch points at today.
  defp clone_at!(repo, ref, dir, cwd) do
    path = Path.join(cwd, dir)
    File.mkdir_p!(path)
    cmd!("git", ["init", "--quiet"], cd: path)
    cmd!("git", ["fetch", "--quiet", "--depth=1", repo, ref], cd: path)
    cmd!("git", ["checkout", "--quiet", "FETCH_HEAD"], cd: path)
  end

  defp build_gl4es(tmpdir) do
    IO.puts("    Cloning and building GL4ES...")
    clone_at!(@gl4es_repo, @gl4es_ref, "gl4es", tmpdir)
    gl4es_dir = Path.join(tmpdir, "gl4es")
    gl4es_build = Path.join(gl4es_dir, "build")
    File.mkdir_p!(gl4es_build)

    cmd!(
      "emcmake",
      [
        "cmake",
        "..",
        "-DCMAKE_BUILD_TYPE=RelWithDebInfo",
        "-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
        "-DNOX11=ON",
        "-DNOEGL=ON",
        "-DSTATICLIB=ON"
      ],
      cd: gl4es_build
    )

    cmd!("make", ["-j#{System.schedulers_online()}"], cd: gl4es_build)
    gl4es_dir
  end

  defp check_prerequisites!(commands) do
    for cmd <- commands do
      unless System.find_executable(cmd) do
        raise "Required command '#{cmd}' not found in PATH.\nFor Emscripten: source <emsdk>/emsdk_env.sh"
      end
    end
  end

  defp cmd!(command, args, opts) do
    cd = Keyword.get(opts, :cd, ".")

    case System.cmd(command, args, cd: cd, stderr_to_stdout: true) do
      {_output, 0} -> :ok
      {output, code} -> raise "#{command} failed (exit #{code}):\n#{output}"
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
