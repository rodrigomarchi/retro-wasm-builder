defmodule Mix.Tasks.Arcade.GameData.ScummvmBass do
  @moduledoc """
  Downloads Beneath a Steel Sky (CD version) game data from ScummVM extras.

  The CD version (~66 MB) includes full voice acting with a professional cast.
  Files: SKY.DNR (data index) and SKY.DSK (main data with speech).
  """

  @bass_url "https://downloads.scummvm.org/frs/extras/Beneath%20a%20Steel%20Sky/bass-cd-1.2.zip"
  @bass_sha256 "53209b9400eab6fd7fa71518b2f357c8de75cfeaa5ba57024575ab79cc974593"
  @data_files ~w(SKY.DNR SKY.DSK)
  @min_dsk_size 60_000_000

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    File.mkdir_p!(dest_dir)
    marker = Path.join(dest_dir, "SKY.DSK")

    if File.exists?(marker) do
      IO.puts("    Beneath a Steel Sky — already exists, skipping")
    else
      IO.puts("    Downloading Beneath a Steel Sky (CD)...")
      zip_dest = Path.join(dest_dir, "bass-cd.zip")
      download_file!(@bass_url, zip_dest)
      verify_sha256!(zip_dest, @bass_sha256)

      IO.puts("    Extracting game data...")
      cmd!("unzip", ["-o", "-j", zip_dest, "-d", dest_dir], cd: dest_dir)
      File.rm(zip_dest)

      # Normalize filenames to uppercase
      normalize_filenames!(dest_dir)

      # Verify CD version (SKY.DSK must be > 60 MB)
      verify_cd_version!(dest_dir)

      total_size =
        @data_files
        |> Enum.map(&Path.join(dest_dir, &1))
        |> Enum.filter(&File.exists?/1)
        |> Enum.reduce(0, fn f, acc -> acc + File.stat!(f).size end)

      IO.puts("    Beneath a Steel Sky CD data (#{format_size(total_size)})")
    end

    :ok
  end

  @spec data_files() :: [String.t()]
  def data_files, do: @data_files

  defp normalize_filenames!(dir) do
    case File.ls(dir) do
      {:ok, entries} -> Enum.each(entries, &maybe_rename_upper(dir, &1))
      {:error, _} -> :ok
    end
  end

  defp maybe_rename_upper(dir, entry) do
    upper = String.upcase(entry)

    if upper != entry do
      File.rename!(Path.join(dir, entry), Path.join(dir, upper))
    end
  end

  defp verify_cd_version!(dir) do
    dsk_path = Path.join(dir, "SKY.DSK")

    unless File.exists?(dsk_path) do
      raise "SKY.DSK not found after extraction — download may have failed"
    end

    dsk_size = File.stat!(dsk_path).size

    if dsk_size < @min_dsk_size do
      raise "SKY.DSK is #{format_size(dsk_size)} — expected > 60 MB for CD version. " <>
              "This may be the floppy version."
    end

    dnr_path = Path.join(dir, "SKY.DNR")

    unless File.exists?(dnr_path) do
      raise "SKY.DNR not found after extraction"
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

  defp verify_sha256!(path, expected) do
    actual =
      path |> File.read!() |> then(&:crypto.hash(:sha256, &1)) |> Base.encode16(case: :lower)

    unless actual == expected do
      File.rm(path)
      raise "Beneath a Steel Sky zip checksum mismatch: expected #{expected}, got #{actual}"
    end
  end
end
