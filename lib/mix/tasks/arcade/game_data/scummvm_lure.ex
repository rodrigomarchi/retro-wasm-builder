defmodule Mix.Tasks.Arcade.GameData.ScummvmLure do
  @moduledoc """
  Downloads Lure of the Temptress game data from ScummVM extras.

  The English PC version (a 5.7 MB zip, checked by SHA-256) is Revolution
  Software's debut game (1992), released as freeware: its executable, the VGA
  and EGA graphics (DISK1-4), the manual and the copy-protection sheet as PDFs,
  ScummVM's README and notes, and its LICENSE.txt. Every file is served as
  released, byte for byte; only the names are lowercased for the case-sensitive
  HTTP filesystem. lure.dat, the engine's own data, comes from ScummVM.
  """

  @lure_url "https://downloads.scummvm.org/frs/extras/Lure%20of%20the%20Temptress/lure-1.1.zip"
  @lure_sha256 "f3178245a1483da1168c3a11e70b65d33c389f1f5df63d4f3a356886c1890108"
  @marker_file "disk1.vga"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    File.mkdir_p!(dest_dir)
    marker = Path.join(dest_dir, @marker_file)

    if File.exists?(marker) do
      IO.puts("    Lure of the Temptress — already exists, skipping")
    else
      IO.puts("    Downloading Lure of the Temptress...")
      zip_dest = Path.join(dest_dir, "lure.zip")
      download_file!(@lure_url, zip_dest)
      verify_sha256!(zip_dest, @lure_sha256)

      IO.puts("    Extracting game data...")
      cmd!("unzip", ["-o", "-j", zip_dest, "-d", dest_dir])
      File.rm(zip_dest)

      normalize_filenames!(dest_dir)
      verify_data!(dest_dir)

      total_size = dir_size(dest_dir)
      IO.puts("    Lure of the Temptress game data (#{format_size(total_size)})")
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
      raise "Lure of the Temptress zip checksum mismatch: expected #{expected}, got #{actual}"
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
