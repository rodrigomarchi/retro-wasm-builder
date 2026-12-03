defmodule Mix.Tasks.Arcade.BuildFteEngine do
  @moduledoc """
  Compiles FTEQW (a limit-removing Quake engine) to WebAssembly and packages
  games on it.

  FTEQW runs maps past the vanilla engine's limits (BSP2, more leafs, models
  and edicts), which LibreQuake needs. Its web target fetches each game file
  over HTTP before the engine starts, from the `files` map in the page — so
  there is no Emscripten `.data` package: the game's files sit beside the page
  at their own paths.

  Engine artifacts (in `engine_dir`):
  - ftewebgl.js, ftewebgl.wasm
  - fteshell.html — FTE's own web shell, the page each game is made from
  """

  @fteqw_repo "https://github.com/fte-team/fteqw.git"
  @fteqw_commit "f09ac7c"

  @files_marker "\tfiles:\n\t{"
  @print_marker "\tprint: function(msg)"
  @service_worker ~S|navigator.serviceWorker.register("fte_pwa_sw.js"|

  @spec build(String.t()) :: :ok
  def build(engine_dir) do
    IO.puts("  Building FTEQW (web target)...")
    check_prerequisites!(["emcc", "embuilder", "em-config", "git", "make"])

    File.mkdir_p!(engine_dir)
    tmpdir = Path.join(System.tmp_dir!(), "fte_build_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)
      src = Path.join(tmpdir, "fteqw")
      cmd!("git", ["clone", "--quiet", @fteqw_repo, src])
      cmd!("git", ["-C", src, "checkout", "--quiet", @fteqw_commit])

      fte_engine = Path.join(src, "engine")
      provide_zlib(fte_engine)

      IO.puts("    Compiling (this may take a few minutes)...")

      cmd!(
        "make",
        [
          "web-rel",
          "-j#{System.schedulers_online()}",
          "EMSDK=1",
          # Emscripten no longer exports malloc/free by default; FTE's JS
          # library (web/ftejslib.js) calls both.
          "WEB_PREJS=--pre-js web/prejs.js -sEXPORTED_FUNCTIONS=_main,_malloc,_free"
        ],
        cd: fte_engine
      )

      release = Path.join(fte_engine, "release")

      for file <- ["ftewebgl.js", "ftewebgl.wasm"] do
        File.cp!(Path.join(release, file), Path.join(engine_dir, file))
        IO.puts("    #{file} (#{format_size(File.stat!(Path.join(release, file)).size)})")
      end

      File.cp!(
        Path.join([fte_engine, "web", "fteshell.html"]),
        Path.join(engine_dir, "fteshell.html")
      )
    after
      File.rm_rf!(tmpdir)
    end

    :ok
  end

  @doc """
  Packages a game on the FTE engine: the engine files, the game's files (from
  `game_data_dir`, keeping their paths) and a page that lists them all.

  Options:
  - `:args` — the engine command line.
  - `:extra_files` — `%{path => contents}` written into the game's tree (and
    listed in the page) beside its data, e.g. a config the args execute.
  """
  @spec package(String.t(), String.t(), String.t(), keyword()) :: :ok
  def package(engine_dir, game_data_dir, output_dir, opts \\ []) do
    File.rm_rf!(output_dir)
    File.mkdir_p!(output_dir)

    for file <- ["ftewebgl.js", "ftewebgl.wasm"] do
      File.cp!(Path.join(engine_dir, file), Path.join(output_dir, file))
    end

    File.cp_r!(game_data_dir, output_dir)

    for {path, contents} <- Keyword.get(opts, :extra_files, %{}) do
      dest = Path.join(output_dir, path)
      File.mkdir_p!(Path.dirname(dest))
      File.write!(dest, contents)
    end

    files =
      output_dir
      |> Path.join("**")
      |> Path.wildcard()
      |> Enum.filter(&File.regular?/1)
      |> Enum.map(&Path.relative_to(&1, output_dir))
      |> Enum.reject(&(&1 in ["ftewebgl.js", "ftewebgl.wasm"]))
      |> Enum.sort()

    page =
      shell(
        File.read!(Path.join(engine_dir, "fteshell.html")),
        files,
        Keyword.get(opts, :args, [])
      )

    File.write!(Path.join(output_dir, "index.html"), page)
    IO.puts("    index.html (#{length(files)} game files listed)")
    :ok
  end

  @doc """
  Makes a game's page from FTE's web shell: the shell's example `files` block
  becomes the game's own files (each fetched from the same path beside the
  page), the game starts without the file-drop prompt, `args` become its
  command line, and the shell no longer registers a service worker (FTE's
  offline-install script, which the arcade does not ship). The shell is
  checked in with CRLF line ends; the page has LF ones.
  """
  @spec shell(String.t(), [String.t()], [String.t()]) :: String.t()
  def shell(html, files, args) do
    html = String.replace(html, "\r\n", "\n")
    {head, rest} = split!(html, @files_marker)
    {_example, tail} = split!(rest, @print_marker)

    entries = Enum.map_join(files, ",\n", &"\t\t#{Jason.encode!(&1)}: #{Jason.encode!(&1)}")

    config =
      "\tfiles:\n\t{\n" <>
        entries <>
        "\n\t},\n\tautostart: true,\n\targuments: #{Jason.encode!(args)},\n"

    page = head <> config <> @print_marker <> tail
    drop_service_worker(page)
  end

  defp drop_service_worker(page) do
    case Regex.run(~r/^if \("serviceWorker" in navigator\)\n.*\n/m, page) do
      [registration] ->
        if String.contains?(registration, @service_worker),
          do: String.replace(page, registration, ""),
          else: raise(ArgumentError, "fteshell.html registers an unexpected service worker")

      nil ->
        page
    end
  end

  defp split!(html, marker) do
    case String.split(html, marker, parts: 2) do
      [before, after_marker] -> {before, after_marker}
      _ -> raise ArgumentError, "fteshell.html has no #{inspect(marker)}"
    end
  end

  # FTE's makelibs builds zlib with zlib's own ./configure, which on macOS
  # makes an empty archive with emcc (and the link then fails on inflate).
  # Emscripten's zlib port is the same library: makelibs skips its own when
  # libz.a is already there.
  defp provide_zlib(fte_engine) do
    cmd!("embuilder", ["build", "zlib"])
    {cache, 0} = System.cmd("em-config", ["CACHE"])
    sysroot = Path.join(String.trim(cache), "sysroot")
    libs = Path.join(fte_engine, "libs-wasm32-unknown-emscripten")
    File.mkdir_p!(libs)

    File.cp!(
      Path.join([sysroot, "lib", "wasm32-emscripten", "libz.a"]),
      Path.join(libs, "libz.a")
    )

    for header <- ["zlib.h", "zconf.h"] do
      File.cp!(Path.join([sysroot, "include", header]), Path.join(libs, header))
    end
  end

  defp check_prerequisites!(commands) do
    for command <- commands do
      unless System.find_executable(command) do
        raise "Required command '#{command}' not found in PATH.\nFor Emscripten: source <emsdk>/emsdk_env.sh"
      end
    end
  end

  defp cmd!(command, args, opts \\ []) do
    case System.cmd(command, args, [stderr_to_stdout: true] ++ opts) do
      {_output, 0} ->
        :ok

      {output, code} ->
        raise "#{command} failed (exit #{code}):\n#{String.slice(output, -4000, 4000)}"
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
