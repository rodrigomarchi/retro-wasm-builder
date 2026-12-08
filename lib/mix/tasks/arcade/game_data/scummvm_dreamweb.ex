defmodule Mix.Tasks.Arcade.GameData.ScummvmDreamweb do
  @moduledoc """
  Downloads Dreamweb (CD UK version) game data from ScummVM extras.

  The CD version (~215 MB zip, checked by SHA-256) includes full voice acting
  via raw PCM files in the SPEECH/ subdirectory, and its license.txt. Its
  licence lets the game be given away, not changed: every file is served as
  released, byte for byte. Only the names are lowercased, since the ScummVM
  HTTP filesystem is case-sensitive.
  """

  @dreamweb_url "https://downloads.scummvm.org/frs/extras/Dreamweb/dreamweb-cd-uk-1.0.zip"
  @dreamweb_sha256 "c479ca9b925224d76a105c577ed8f0d90bdf9f39791b8a6eb00216578ec023c2"
  @marker_file "dreamweb.r00"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    File.mkdir_p!(dest_dir)
    marker = Path.join(dest_dir, @marker_file)

    if File.exists?(marker) do
      IO.puts("    Dreamweb — already exists, skipping")
    else
      IO.puts("    Downloading Dreamweb (CD UK)...")
      zip_dest = Path.join(dest_dir, "dreamweb-cd.zip")
      download_file!(@dreamweb_url, zip_dest)
      verify_sha256!(zip_dest, @dreamweb_sha256)

      IO.puts("    Extracting game data...")
      # Extract preserving directory structure (SPEECH/ subdirectory)
      cmd!("unzip", ["-o", zip_dest, "-d", dest_dir])
      File.rm(zip_dest)

      # Normalize ALL filenames to lowercase recursively
      normalize_filenames_recursive!(dest_dir)

      # Verify CD version (SPEECH/ directory must exist)
      verify_cd_version!(dest_dir)

      total_size = dir_size_recursive(dest_dir)
      IO.puts("    Dreamweb CD game data (#{format_size(total_size)})")
    end

    :ok
  end

  defp normalize_filenames_recursive!(dir) do
    case File.ls(dir) do
      {:ok, entries} -> Enum.each(entries, &normalize_entry(dir, &1))
      {:error, _} -> :ok
    end
  end

  defp normalize_entry(dir, entry) do
    lower = String.downcase(entry)
    src = Path.join(dir, entry)

    new_path =
      if lower != entry do
        dest = Path.join(dir, lower)
        File.rename!(src, dest)
        dest
      else
        src
      end

    if File.dir?(new_path), do: normalize_filenames_recursive!(new_path)
  end

  defp verify_cd_version!(dir) do
    marker_path = Path.join(dir, @marker_file)

    unless File.exists?(marker_path) do
      raise "#{@marker_file} not found after extraction — download may have failed"
    end

    speech_dir = Path.join(dir, "speech")

    unless File.dir?(speech_dir) do
      raise "speech/ directory not found — this may not be the CD version"
    end
  end

  defp verify_sha256!(path, expected) do
    actual =
      path |> File.read!() |> then(&:crypto.hash(:sha256, &1)) |> Base.encode16(case: :lower)

    unless actual == expected do
      File.rm(path)
      raise "Dreamweb zip checksum mismatch: expected #{expected}, got #{actual}"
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

  defp dir_size_recursive(dir) do
    dir
    |> File.ls!()
    |> Enum.reduce(0, fn entry, acc ->
      path = Path.join(dir, entry)

      cond do
        File.regular?(path) -> acc + File.stat!(path).size
        File.dir?(path) -> acc + dir_size_recursive(path)
        true -> acc
      end
    end)
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
