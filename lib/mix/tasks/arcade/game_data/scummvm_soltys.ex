defmodule Mix.Tasks.Arcade.GameData.ScummvmSoltys do
  @moduledoc """
  Downloads Soltys (English version) game data from ScummVM extras.

  LK Avalon's 1995 Polish adventure, in its English freeware release of 2011
  (a 3.5 MB zip, checked by SHA-256): vol.cat, vol.dat and its license.txt.
  Every file is served as released, byte for byte; only the names are
  lowercased for the case-sensitive HTTP filesystem.
  """

  @soltys_url "https://downloads.scummvm.org/frs/extras/Soltys/soltys-en-v1.0.zip"
  @soltys_sha256 "87b89e654b8a5b8ebe342cb4c5c6049ab9a43a5efb474d9c49bafb77dcce48f6"
  @marker_file "vol.dat"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    File.mkdir_p!(dest_dir)
    marker = Path.join(dest_dir, @marker_file)

    if File.exists?(marker) do
      IO.puts("    Soltys — already exists, skipping")
    else
      IO.puts("    Downloading Soltys (English)...")
      zip_dest = Path.join(dest_dir, "soltys.zip")
      download_file!(@soltys_url, zip_dest)
      verify_sha256!(zip_dest, @soltys_sha256)

      IO.puts("    Extracting game data...")
      cmd!("unzip", ["-o", "-j", zip_dest, "-d", dest_dir])
      File.rm(zip_dest)

      normalize_filenames!(dest_dir)
      verify_data!(dest_dir)

      total_size = dir_size(dest_dir)
      IO.puts("    Soltys game data (#{format_size(total_size)})")
    end

    :ok
  end

  defp normalize_filenames!(dir) do
    case File.ls(dir) do
      {:ok, entries} -> Enum.each(entries, &maybe_rename_lower(dir, &1))
      {:error, _} -> :ok
    end
  end

  defp maybe_rename_lower(dir, entry) do
    lower = String.downcase(entry)

    if lower != entry do
      File.rename!(Path.join(dir, entry), Path.join(dir, lower))
    end
  end

  defp verify_data!(dir) do
    marker_path = Path.join(dir, @marker_file)

    unless File.exists?(marker_path) do
      raise "#{@marker_file} not found after extraction — download may have failed"
    end
  end

  defp verify_sha256!(path, expected) do
    actual =
      path |> File.read!() |> then(&:crypto.hash(:sha256, &1)) |> Base.encode16(case: :lower)

    unless actual == expected do
      File.rm(path)
      raise "Soltys zip checksum mismatch: expected #{expected}, got #{actual}"
    end
  end

  defp download_file!(url, dest) do
    case System.cmd("curl", ["-fsSL", "-o", dest, "--retry", "3", "--retry-all-errors", url],
           stderr_to_stdout: true
         ) do
      {_output, 0} -> :ok
      {output, code} -> raise "Download failed (exit #{code}): #{url}\n#{output}"
    end
  end

  defp cmd!(command, args) do
    case System.cmd(command, args, stderr_to_stdout: true) do
      {_output, 0} -> :ok
      {output, code} -> raise "#{command} failed (exit #{code}):\n#{output}"
    end
  end

  defp dir_size(dir) do
    dir
    |> File.ls!()
    |> Enum.map(&Path.join(dir, &1))
    |> Enum.filter(&File.regular?/1)
    |> Enum.reduce(0, fn f, acc -> acc + File.stat!(f).size end)
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
