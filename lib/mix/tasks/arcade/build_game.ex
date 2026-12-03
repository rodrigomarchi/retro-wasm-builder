defmodule Mix.Tasks.Arcade.BuildGame do
  @moduledoc """
  Packages a single arcade game by combining engine artifacts with game-specific data.

  Uses Emscripten's `file_packager.py` to generate a per-game `game.data` file
  containing only the files needed for that specific game, plus the engine's
  own `preload/` tree when it has one (Qwasm's id1/*.cfg).

  An engine linked with its own `--preload-file` (Dwasm's wasm/fs, with its
  first-run `defaults/prboomX.cfg`) fetches a package named `index.data`
  itself, so the game's package is never called that: with both named
  `index.data` the page downloaded the game data twice and the engine read its
  own files out of the game's bytes. The engine's `index.data` ships beside
  the game's when it has one.

  Options:
  - `:args` — default command line for the engine, baked into the page for
    when its URL has no query string (Dwasm/Qwasm read `?-arg&value` as argv).
  """

  @args_begin "<!-- rhc-args:begin -->"
  @args_end "<!-- rhc-args:end -->"

  @spec package(String.t(), String.t(), String.t(), keyword()) :: :ok
  def package(engine_dir, game_data_dir, output_dir, opts \\ []) do
    File.mkdir_p!(output_dir)

    # Copy engine artifacts (html, wasm)
    for file <- ["index.html", "index.wasm"] do
      src = Path.join(engine_dir, file)

      if File.exists?(src) do
        File.cp!(src, Path.join(output_dir, file))
      else
        raise "Engine artifact #{file} not found in #{engine_dir}"
      end
    end

    engine_package = Path.join(engine_dir, "index.data")
    output_package = Path.join(output_dir, "index.data")

    if File.exists?(engine_package),
      do: File.cp!(engine_package, output_package),
      else: File.rm(output_package)

    # Generate game.data via file_packager.py (use relative paths to avoid
    # absolute build-machine paths being embedded in the generated JS)
    file_packager = find_file_packager!()
    engine_preload = Path.join(engine_dir, "preload")

    preloads =
      if File.dir?(engine_preload),
        do: ["#{game_data_dir}@/", "#{engine_preload}@/"],
        else: ["#{game_data_dir}@/"]

    cmd!(
      "python3",
      [file_packager, "game.data", "--preload"] ++ preloads ++ ["--js-output=index_data.js"],
      cd: output_dir
    )

    case Keyword.get(opts, :args) do
      nil -> :ok
      args -> bake_args(Path.join(output_dir, "index.html"), args)
    end

    # Combine: data loader JS (must come first) + engine JS
    engine_js = File.read!(Path.join(engine_dir, "index.js"))
    data_js = File.read!(Path.join(output_dir, "index_data.js"))
    File.write!(Path.join(output_dir, "index.js"), data_js <> "\n" <> engine_js)
    File.rm!(Path.join(output_dir, "index_data.js"))

    # Print summary
    for file <- ["index.html", "index.js", "index.wasm", "index.data", "game.data"] do
      path = Path.join(output_dir, file)

      if File.exists?(path) do
        IO.puts("    #{file} (#{format_size(File.stat!(path).size)})")
      end
    end

    :ok
  end

  @doc """
  Returns `html` with a script that sets `Module.arguments` to `args` when the
  page was opened without a query string. It goes right before the engine's
  `<script async src=index.js>` (after the shell's own `Module` script), so a
  `?-arg&value` URL still overrides it.
  """
  @spec inject_args(String.t(), [String.t()]) :: String.t()
  def inject_args(html, args) do
    html =
      String.replace(html, ~r/#{Regex.escape(@args_begin)}.*?#{Regex.escape(@args_end)}/s, "")

    script =
      @args_begin <>
        "<script>Module.arguments.length||(Module.arguments=#{Jason.encode!(args)})</script>" <>
        @args_end

    case :binary.match(html, "<script async src=index.js>") do
      {pos, _} ->
        binary_part(html, 0, pos) <> script <> binary_part(html, pos, byte_size(html) - pos)

      :nomatch ->
        raise ArgumentError, "index.html has no <script async src=index.js>"
    end
  end

  defp bake_args(html_path, args) do
    File.write!(html_path, inject_args(File.read!(html_path), args))
    IO.puts("    index.html: default args #{Enum.join(args, " ")}")
  end

  defp find_file_packager! do
    emcc_path = System.find_executable("emcc") || raise("emcc not found in PATH")

    real_emcc = resolve_symlink(emcc_path)
    emcc_dir = Path.dirname(real_emcc)

    candidates = [
      Path.join([emcc_dir, "tools", "file_packager.py"]),
      Path.join([emcc_dir, "..", "libexec", "tools", "file_packager.py"]),
      Path.join([Path.dirname(emcc_path), "tools", "file_packager.py"])
    ]

    Enum.find(candidates, &File.exists?/1) ||
      raise("file_packager.py not found. Searched:\n#{Enum.join(candidates, "\n")}")
  end

  defp resolve_symlink(path) do
    case System.cmd("readlink", ["-f", path], stderr_to_stdout: true) do
      {resolved, 0} -> String.trim(resolved)
      _ -> path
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
