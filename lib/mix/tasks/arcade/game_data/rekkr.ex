defmodule Mix.Tasks.Arcade.GameData.Rekkr do
  @moduledoc """
  Downloads REKKR's standalone IWAD (rekkrsa.wad), the 2019 release its author,
  Revae, published himself: the "STANDALONE DOWNLOAD" of his downloads page
  (archived July 2019), a Google Drive file he shares. It is served unmodified.

  The /idgames rekkr.zip is the PWAD variant: it needs textures from DOOM's own
  IWAD, so PrBoom+ refuses to start it alone.
  """

  @rekkr_url "https://drive.usercontent.google.com/download?id=1IzwaDIuTebImCjf8fnoyrNvx1I4slqLa&export=download&confirm=t"
  @rekkr_sha256 "aec26e9433caf7bebe786ad1f3dfe5f55ea17e80ec4ff4248fcfa035ec74caba"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    dest = Path.join(dest_dir, "rekkrsa.wad")

    if File.exists?(dest) do
      IO.puts("    rekkrsa.wad — already exists, skipping")
    else
      tmpdir = Path.join(System.tmp_dir!(), "rekkr_#{System.unique_integer([:positive])}")

      try do
        File.mkdir_p!(tmpdir)
        zip_path = Path.join(tmpdir, "rekkr.zip")

        IO.puts("    Downloading REKKR standalone (its author's release)...")
        download_file!(@rekkr_url, zip_path)

        IO.puts("    Extracting rekkrsa.wad...")
        cmd!("unzip", ["-o", zip_path, "-d", tmpdir], cd: tmpdir)

        wad_file = find_file_recursive(tmpdir, "rekkrsa.wad")

        if wad_file do
          verify_sha256!(wad_file, @rekkr_sha256)
          File.cp!(wad_file, dest)
          IO.puts("    rekkrsa.wad (#{format_size(File.stat!(dest).size)})")
        else
          raise "rekkrsa.wad not found in REKKR archive"
        end
      after
        File.rm_rf!(tmpdir)
      end
    end

    :ok
  end

  @spec wad_files() :: [String.t()]
  def wad_files, do: ["rekkrsa.wad"]

  defp find_file_recursive(dir, target_name) do
    target_lower = String.downcase(target_name)

    dir
    |> File.ls!()
    |> Enum.reduce_while(nil, fn entry, _acc ->
      search_entry(Path.join(dir, entry), entry, target_lower, target_name)
    end)
  end

  defp search_entry(path, entry, target_lower, target_name) do
    cond do
      String.downcase(entry) == target_lower -> {:halt, path}
      File.dir?(path) -> search_subdir(path, target_name)
      true -> {:cont, nil}
    end
  end

  defp search_subdir(path, target_name) do
    case find_file_recursive(path, target_name) do
      nil -> {:cont, nil}
      found -> {:halt, found}
    end
  end

  defp verify_sha256!(path, expected) do
    actual =
      path |> File.read!() |> then(&:crypto.hash(:sha256, &1)) |> Base.encode16(case: :lower)

    unless actual == expected do
      raise "rekkrsa.wad checksum mismatch: expected #{expected}, got #{actual}"
    end
  end

  defp download_file!(url, dest) do
    case System.cmd(
           "curl",
           ["-fsSL", "-o", dest, "--retry", "3", "--retry-all-errors", "-L", url],
           stderr_to_stdout: true
         ) do
      {_output, 0} -> :ok
      {output, code} -> raise "Download failed (exit #{code}): #{url}\n#{output}"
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
