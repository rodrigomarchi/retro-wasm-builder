defmodule Mix.Tasks.Arcade.HttpIndex do
  @moduledoc """
  Generates `index.json` files for ScummVM's HTTP virtual filesystem.

  ScummVM's Emscripten backend uses an HTTP-based filesystem where each directory
  needs an `index.json` mapping filenames to sizes (for files) or nested objects
  (for subdirectories). This replaces the Python `build-make_http_index.py` script.

  Format: `{"filename.dat": 12345, "subdir": {"file.txt": 678}}`
  """

  @spec generate(String.t()) :: :ok
  def generate(dir) do
    index = build_index(dir)
    json = Jason.encode!(index, pretty: true)
    File.write!(Path.join(dir, "index.json"), json)
    :ok
  end

  @doc """
  Generates `index.json` in the given directory AND in every subdirectory
  recursively. ScummVM's HTTP filesystem fetches `index.json` per-directory,
  so games with subdirectories (e.g. Dreamweb's `speech/`) need an
  `index.json` at each level.
  """
  @spec generate_recursive(String.t()) :: :ok
  def generate_recursive(dir) do
    generate(dir)

    dir
    |> File.ls!()
    |> Enum.each(fn entry ->
      path = Path.join(dir, entry)
      if File.dir?(path), do: generate_recursive(path)
    end)

    :ok
  end

  @spec build_index(String.t()) :: map()
  defp build_index(dir) do
    dir
    |> File.ls!()
    |> Enum.reject(&(&1 == "index.json"))
    |> Enum.sort()
    |> Map.new(fn entry ->
      path = Path.join(dir, entry)

      if File.dir?(path) do
        {entry, build_index(path)}
      else
        {entry, File.stat!(path).size}
      end
    end)
  end
end
