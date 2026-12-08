defmodule Mix.Tasks.Arcade.GameData.Wolf3dShareware do
  @moduledoc "Downloads Wolfenstein 3D shareware Episode 1 data files (.wl1)."

  @wolf3d_url "https://archive.org/download/Wolfenstein3d/Wolfenstein3dV14sw.ZIP"
  # Its .WL1 files are byte for byte those of Apogee's 1992 v1.4 installer
  # (Wolfenstein3dV1.4installersw1992apogeeSoftwareLtd.action.zip, same item).
  @wolf3d_sha256 "0e7a7275ff910af104f6050926b51dbeeea89fa03afbd4c5019c0e7153dd42f7"

  @shareware_files ~w(
    AUDIOHED.WL1
    AUDIOT.WL1
    GAMEMAPS.WL1
    MAPHEAD.WL1
    VGADICT.WL1
    VGAGRAPH.WL1
    VGAHEAD.WL1
    VSWAP.WL1
  )

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    marker = Path.join(dest_dir, "VSWAP.WL1")

    if File.exists?(marker) do
      IO.puts("    Wolf3D shareware — already exists, skipping")
    else
      zip_dest = Path.join(dest_dir, "wolf3d_shareware.zip")
      IO.puts("    Downloading Wolfenstein 3D shareware v1.4...")
      download_file!(@wolf3d_url, zip_dest)
      verify_sha256!(zip_dest, @wolf3d_sha256)

      IO.puts("    Extracting shareware data...")
      cmd!("unzip", ["-o", "-j", zip_dest, "-d", dest_dir], cd: dest_dir)
      File.rm(zip_dest)

      # Verify essential files exist (case-insensitive — normalize to uppercase)
      normalize_filenames!(dest_dir)
      verify_files!(dest_dir)

      total_size =
        @shareware_files
        |> Enum.map(&Path.join(dest_dir, &1))
        |> Enum.filter(&File.exists?/1)
        |> Enum.reduce(0, fn f, acc -> acc + File.stat!(f).size end)

      IO.puts("    Wolf3D shareware data (#{format_size(total_size)})")
    end

    :ok
  end

  @spec data_files() :: [String.t()]
  def data_files, do: @shareware_files

  defp normalize_filenames!(dir) do
    case File.ls(dir) do
      {:ok, entries} -> Enum.each(entries, &maybe_rename_upper(dir, &1))
      {:error, _} -> :ok
    end
  end

  defp maybe_rename_upper(dir, entry) do
    upper = String.upcase(entry)

    if upper != entry and upper in @shareware_files do
      File.rename!(Path.join(dir, entry), Path.join(dir, upper))
    end
  end

  defp verify_files!(dir) do
    missing =
      Enum.reject(@shareware_files, fn f -> File.exists?(Path.join(dir, f)) end)

    unless missing == [] do
      raise "Missing Wolf3D shareware files: #{Enum.join(missing, ", ")}"
    end
  end

  defp verify_sha256!(path, expected) do
    actual =
      path |> File.read!() |> then(&:crypto.hash(:sha256, &1)) |> Base.encode16(case: :lower)

    unless actual == expected do
      File.rm(path)
      raise "Wolf3D shareware zip checksum mismatch: expected #{expected}, got #{actual}"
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
end
