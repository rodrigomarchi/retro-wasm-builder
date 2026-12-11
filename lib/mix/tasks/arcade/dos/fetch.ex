defmodule Mix.Tasks.Arcade.Dos.Fetch do
  @moduledoc """
  Downloads the DOS family's archives into a cache, checks each by SHA-256,
  and unpacks a FreeDOS package the way its installer does: every file but the
  package's own `SOURCE/` tree, which ships beside the game instead.

  A cached file whose checksum still matches is never downloaded again, so a
  rebuild costs no traffic. A file whose checksum does not match is deleted
  before the build fails, so a bad download cannot linger in the cache.
  """

  @doc "Make `dest` hold `url`'s bytes with the given SHA-256, downloading only when needed."
  @spec fetch!(String.t(), String.t(), String.t()) :: :ok
  def fetch!(url, dest, sha256) do
    if File.regular?(dest) and sha256_file(dest) == sha256 do
      :ok
    else
      File.mkdir_p!(Path.dirname(dest))
      download!(url, dest)
      verify!(url, dest, sha256)
    end
  end

  @doc "The lowercase hex SHA-256 of a file."
  @spec sha256_file(String.t()) :: String.t()
  def sha256_file(path) do
    path
    |> File.stream!(65_536)
    |> Enum.reduce(:crypto.hash_init(:sha256), &:crypto.hash_update(&2, &1))
    |> :crypto.hash_final()
    |> Base.encode16(case: :lower)
  end

  @doc """
  Unpack every file of a package zip into `dest_dir` except its `SOURCE/` tree,
  keeping the zip's own paths. Returns the paths written, relative to `dest_dir`.
  """
  @spec extract!(String.t(), String.t()) :: [String.t()]
  def extract!(zip_path, dest_dir) do
    files = Enum.reject(file_names(zip_path), &source?/1)
    File.mkdir_p!(dest_dir)

    unless files == [] do
      {:ok, _} =
        :zip.extract(String.to_charlist(zip_path),
          file_list: Enum.map(files, &String.to_charlist/1),
          cwd: String.to_charlist(dest_dir)
        )
    end

    files
  end

  @doc """
  Unpack every file of a zip into `dest_dir`, keeping its paths (for the
  classic programs, whose archives are not FreeDOS packages). Returns the
  paths written, relative to `dest_dir`.
  """
  @spec extract_all!(String.t(), String.t()) :: [String.t()]
  def extract_all!(zip_path, dest_dir) do
    files = file_names(zip_path)
    File.mkdir_p!(dest_dir)

    # Info-ZIP's unzip, not :zip: a DOS self-extractor (a program with the zip
    # appended) lists under :zip but fails to extract.
    case System.cmd("unzip", ["-qq", "-o", zip_path, "-d", dest_dir], stderr_to_stdout: true) do
      # Exit 1 is a warning (a self-extractor's leading program); the files are out.
      {_out, code} when code in [0, 1] -> files
      {out, code} -> raise "unzip #{zip_path} failed (exit #{code}): #{out}"
    end
  end

  @doc """
  Write `out`, a zip of the files under `prefix` in `zip_path` (paths kept),
  leaving out those `exclude` names. Raises when nothing is left.
  """
  @spec repack_tree!(String.t(), String.t(), [Regex.t()], String.t()) :: :ok
  def repack_tree!(zip_path, prefix, exclude, out) do
    {:ok, entries} = :zip.unzip(String.to_charlist(zip_path), [:memory])

    kept =
      for {name, bytes} <- entries,
          name = List.to_string(name),
          String.starts_with?(name, prefix),
          not Enum.any?(exclude, &Regex.match?(&1, name)),
          do: {String.to_charlist(name), bytes}

    if kept == [], do: raise("#{zip_path}: nothing under #{prefix}")
    File.rm(out)
    {:ok, _} = :zip.create(String.to_charlist(out), Enum.sort(kept))
    :ok
  end

  @doc "Whether a package zip carries its own `SOURCE/` tree."
  @spec has_source?(String.t()) :: boolean()
  def has_source?(zip_path), do: Enum.any?(file_names(zip_path), &source?/1)

  defp file_names(zip_path) do
    case :zip.list_dir(String.to_charlist(zip_path)) do
      {:ok, entries} ->
        for {:zip_file, name, _info, _comment, _offset, _size} <- entries,
            name = List.to_string(name),
            not String.ends_with?(name, "/"),
            do: name

      {:error, reason} ->
        # A self-extractor whose zip starts after a program (Jazz Jackrabbit's
        # JAZZ1X.EXE) has no end record :zip can find; Info-ZIP reads it.
        case System.cmd("zipinfo", ["-1", zip_path], stderr_to_stdout: false) do
          {out, code} when code in [0, 1] ->
            out |> String.split("\n", trim: true) |> Enum.reject(&String.ends_with?(&1, "/"))

          _ ->
            raise "Cannot read #{zip_path}: #{inspect(reason)}"
        end
    end
  end

  defp source?(name), do: name |> String.upcase() |> String.starts_with?("SOURCE/")

  defp download!(url, dest) do
    args = ["-fsSL", "-o", dest, "--retry", "3", "--retry-all-errors", url]

    case System.cmd("curl", args, stderr_to_stdout: true) do
      {_output, 0} ->
        :ok

      {output, code} ->
        File.rm(dest)
        raise "Download failed (curl exit #{code}): #{url}\n#{output}"
    end
  end

  defp verify!(url, dest, expected) do
    actual = sha256_file(dest)

    if actual == expected do
      :ok
    else
      File.rm!(dest)
      raise "Checksum mismatch for #{url}: expected #{expected}, got #{actual}"
    end
  end
end
