defmodule Mix.Tasks.Arcade.GameData.ScummvmFotaq do
  @moduledoc """
  Downloads Flight of the Amazon Queen (CD/Talkie version) from ScummVM extras.

  The Talkie version (a 51 MB queen.1c, checked by SHA-256 as its zip) holds
  every asset, its voices and music compressed as MP3 (the engine is built with
  libmad for them). Served as released, with its readme. Freeware since 2004.
  """

  @fotaq_url "https://downloads.scummvm.org/frs/extras/Flight%20of%20the%20Amazon%20Queen/FOTAQ_Talkie-1.1.zip"
  @fotaq_sha256 "a25cdd5e003a0a5e402af99b218cc7ea81ad032cb36b8c05df3bd1167038d8a8"
  @marker_file "queen.1c"
  @min_talkie_size 30_000_000

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    File.mkdir_p!(dest_dir)
    marker = Path.join(dest_dir, @marker_file)

    if File.exists?(marker) do
      IO.puts("    Flight of the Amazon Queen — already exists, skipping")
    else
      IO.puts("    Downloading Flight of the Amazon Queen (CD/Talkie)...")
      zip_dest = Path.join(dest_dir, "fotaq-talkie.zip")
      download_file!(@fotaq_url, zip_dest)
      verify_sha256!(zip_dest, @fotaq_sha256)

      IO.puts("    Extracting game data...")
      cmd!("unzip", ["-o", "-j", zip_dest, "-d", dest_dir])
      File.rm(zip_dest)

      normalize_filenames!(dest_dir)
      verify_talkie_version!(dest_dir)

      size = File.stat!(marker).size
      IO.puts("    Flight of the Amazon Queen Talkie data (#{format_size(size)})")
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

  defp verify_talkie_version!(dir) do
    path = Path.join(dir, @marker_file)

    unless File.exists?(path) do
      raise "#{@marker_file} not found after extraction — download may have failed"
    end

    size = File.stat!(path).size

    if size < @min_talkie_size do
      raise "#{@marker_file} is #{format_size(size)} — expected > 30 MB for Talkie version"
    end
  end

  defp verify_sha256!(path, expected) do
    actual =
      path |> File.read!() |> then(&:crypto.hash(:sha256, &1)) |> Base.encode16(case: :lower)

    unless actual == expected do
      File.rm(path)

      raise "Flight of the Amazon Queen zip checksum mismatch: expected #{expected}, got #{actual}"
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

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
