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
  @fteqw_commit "f09ac7cccd2d713ddf881d3f1324703082c2cfe4"

  @doc "The exact commit this engine is built from."
  @spec refs() :: %{String.t() => String.t()}
  def refs, do: %{"fteqw" => @fteqw_commit}

  @module_marker "var Module = {"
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
      |> Enum.map(&{&1, File.stat!(Path.join(output_dir, &1)).size})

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
  becomes the game's own files, the game starts without the file-drop prompt,
  `args` become its command line — followed by the address's own query, read
  as FTE reads it when a page sets no arguments (see `loader/0`) — and the shell no longer registers a service
  worker (FTE's offline-install script, which the arcade does not ship). The
  shell is checked in with CRLF line ends; the page has LF ones.

  `files` are `{path, size}`: each size is the file's own, in bytes, as the
  page must get it back.

  Each file is a promise from `rhcFetch` (see `loader/0`), not a URL: given
  URLs, FTE requests every file at once, and on a slow link one of those
  HTTP/2 streams waits past nginx's send_timeout, which closes the whole
  connection — every download fails and FTE starts the game without them.
  """
  @spec shell(String.t(), [{String.t(), non_neg_integer()}], [String.t()]) :: String.t()
  def shell(html, files, args) do
    html = String.replace(html, "\r\n", "\n")
    {before_module, module} = split!(html, @module_marker)
    {head, rest} = split!(@module_marker <> module, @files_marker)
    {_example, tail} = split!(rest, @print_marker)

    entries =
      Enum.map_join(files, ",\n", fn {path, size} ->
        "\t\t#{Jason.encode!(path)}: rhcFetch(#{Jason.encode!(path)}, #{size})"
      end)

    config =
      "\tfiles:\n\t{\n" <>
        entries <>
        "\n\t},\n\tautostart: true,\n\targuments: #{Jason.encode!(args)}.concat(rhcQueryArgs()),\n"

    page = before_module <> loader() <> head <> config <> @print_marker <> tail
    drop_service_worker(page)
  end

  @doc """
  The page's download queue: `rhcFetch(url, size)` returns a promise of the
  file's bytes, and the files download one after another, each retried before
  it fails. Progress goes to `Module.setStatus` as `name (loaded/size)`, the
  form FTE's shell draws as a progress bar; a file that still fails says so on
  the page instead of letting the game start without it.

  `size` is the file's own size, written into the page by the build: the
  static host sends a gzipped copy, whose Content-Length is the compressed
  size, while the body the browser hands over is the whole file. A body of
  any other size is a failed download, retried like one.

  `rhcQueryArgs()` is the address's query as more command-line words, split
  on spaces (`?+skill 1 +map lq_e1m1`), as FTE's own shell reads it — and,
  as there, ignored when another page linked here, so a link cannot pass
  commands to a player's game.
  """
  @spec loader() :: String.t()
  def loader do
    ~S"""
    function rhcQueryArgs()
    {
    	var query = decodeURIComponent(window.location.search.substring(1));
    	return query && !document.referrer ? query.split(" ") : [];
    }
    var rhcQueue = Promise.resolve();
    function rhcFetch(url, size)
    {
    	var download = rhcQueue.then(function () { return rhcDownload(url, size, 3); });
    	rhcQueue = download.catch(function () {});
    	return download.catch(function (error)
    	{
    		Module.setStatus("Download failed: " + url + " (" + error.message + "). Reload the page to try again.");
    		Module.setStatus = function () {};
    		throw error;
    	});
    }
    async function rhcDownload(url, size, tries)
    {
    	for (var attempt = 1; ; attempt++)
    	{
    		try
    		{
    			var response = await fetch(url);
    			if (!response.ok)
    				throw new Error("HTTP " + response.status);
    			var reader = response.body.getReader();
    			var chunks = [], loaded = 0;
    			for (;;)
    			{
    				var step = await reader.read();
    				if (step.done)
    					break;
    				chunks.push(step.value);
    				loaded += step.value.length;
    				if (Module.setStatus)
    					Module.setStatus(url + " (" + Math.min(loaded, size) + "/" + size + ")");
    			}
    			if (loaded !== size)
    				throw new Error("got " + loaded + " of " + size + " bytes");
    			return new Blob(chunks).arrayBuffer();
    		}
    		catch (error)
    		{
    			if (attempt >= tries)
    				throw error;
    			await new Promise(function (done) { setTimeout(done, 2000 * attempt); });
    		}
    	}
    }
    """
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
