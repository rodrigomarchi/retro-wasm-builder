defmodule Mix.Tasks.Arcade.BuildGame do
  @moduledoc """
  Packages a single arcade game by combining engine artifacts with game-specific data.

  Uses Emscripten's `file_packager.py` to generate a per-game `index.data` file
  containing only the files needed for that specific game.
  """

  @spec package(String.t(), String.t(), String.t()) :: :ok
  def package(engine_dir, game_data_dir, output_dir) do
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

    # Generate index.data via file_packager.py (use relative paths to avoid
    # absolute build-machine paths being embedded in the generated JS)
    file_packager = find_file_packager!()

    cmd!(
      "python3",
      [
        file_packager,
        "index.data",
        "--preload",
        "#{game_data_dir}@/",
        "--js-output=index_data.js"
      ],
      cd: output_dir
    )

    # Combine: data loader JS (must come first) + engine JS
    engine_js = File.read!(Path.join(engine_dir, "index.js"))
    data_js = File.read!(Path.join(output_dir, "index_data.js"))
    File.write!(Path.join(output_dir, "index.js"), data_js <> "\n" <> engine_js)
    File.rm!(Path.join(output_dir, "index_data.js"))

    # Print summary
    for file <- ["index.html", "index.js", "index.wasm", "index.data"] do
      path = Path.join(output_dir, file)

      if File.exists?(path) do
        IO.puts("    #{file} (#{format_size(File.stat!(path).size)})")
      end
    end

    :ok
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
