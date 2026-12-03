defmodule Mix.Tasks.Arcade.GameData.ScummvmLure do
  @moduledoc """
  Downloads Lure of the Temptress game data from ScummVM extras.

  The English version (~5 MB) is Revolution Software's debut game (1992),
  released as freeware. Files: lure.dat (engine data) and DISK1-4.VGA (graphics).
  All filenames are normalized to lowercase for the case-sensitive HTTP filesystem.
  """

  @lure_url "https://downloads.scummvm.org/frs/extras/Lure%20of%20the%20Temptress/lure-1.1.zip"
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
