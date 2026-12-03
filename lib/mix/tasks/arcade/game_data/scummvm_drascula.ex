defmodule Mix.Tasks.Arcade.GameData.ScummvmDrascula do
  @moduledoc """
  Downloads Drascula: The Vampire Strikes Back game data from ScummVM extras.

  Downloads two archives: the base game (~31 MB) and the MP3 audio pack (~28 MB)
  with voice acting that adds significantly to the comedic experience.
  Files: Packet.001 (game data) and track*.ogg (voice audio).

  The ScummVM HTTP filesystem is case-sensitive and the Drascula engine expects
  lowercase filenames (packet.001, track01.ogg, etc.), so all files are normalized
  to lowercase after extraction. Track filenames are zero-padded
  (track1 → track01) and converted from MP3 to OGG Vorbis — the ScummVM WASM
  binary is compiled with Vorbis support but NOT libmad (MP3).
  """

  @base_url "https://downloads.scummvm.org/frs/extras/Drascula_%20The%20Vampire%20Strikes%20Back/drascula-1.0.zip"
  @audio_url "https://downloads.scummvm.org/frs/extras/Drascula_%20The%20Vampire%20Strikes%20Back/drascula-audio-mp3-2.0.zip"
  @marker_file "packet.001"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    File.mkdir_p!(dest_dir)
    marker = Path.join(dest_dir, @marker_file)

    if File.exists?(marker) do
      IO.puts("    Drascula — already exists, skipping")
    else
      download_base_game!(dest_dir)
      download_audio!(dest_dir)
      normalize_filenames!(dest_dir)
      pad_track_numbers!(dest_dir)
      convert_mp3_to_ogg!(dest_dir)
      verify_data!(dest_dir)

      total_size = dir_size(dest_dir)
      IO.puts("    Drascula game data (#{format_size(total_size)})")
    end

    :ok
  end

  defp download_base_game!(dest_dir) do
    IO.puts("    Downloading Drascula base game...")
    zip_dest = Path.join(dest_dir, "drascula-base.zip")
    download_file!(@base_url, zip_dest)

    IO.puts("    Extracting base game data...")
    cmd!("unzip", ["-o", "-j", zip_dest, "-d", dest_dir])
    File.rm(zip_dest)
  end

  defp download_audio!(dest_dir) do
    IO.puts("    Downloading Drascula MP3 audio pack...")
    zip_dest = Path.join(dest_dir, "drascula-audio.zip")
    download_file!(@audio_url, zip_dest)

    IO.puts("    Extracting audio data...")
    # Extract with -j to flatten directory structure (MP3s into dest_dir directly)
    cmd!("unzip", ["-o", "-j", zip_dest, "-d", dest_dir])
    File.rm(zip_dest)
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

  defp pad_track_numbers!(dir) do
    case File.ls(dir) do
      {:ok, entries} -> Enum.each(entries, &maybe_pad_track(dir, &1))
      {:error, _} -> :ok
    end
  end

  defp maybe_pad_track(dir, entry) do
    case Regex.run(~r/^track(\d+)\.mp3$/, entry) do
      [_match, num] ->
        padded = "track#{String.pad_leading(num, 2, "0")}.mp3"

        if padded != entry do
          File.rename!(Path.join(dir, entry), Path.join(dir, padded))
        end

      nil ->
        :ok
    end
  end

  defp convert_mp3_to_ogg!(dir) do
    check_prerequisite!("ffmpeg")

    mp3_files =
      dir
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".mp3"))
      |> Enum.sort()

    IO.puts("    Converting #{length(mp3_files)} MP3 tracks to OGG Vorbis...")

    Enum.each(mp3_files, fn mp3 ->
      ogg = String.replace_trailing(mp3, ".mp3", ".ogg")
      src = Path.join(dir, mp3)
      dest = Path.join(dir, ogg)
      cmd!("ffmpeg", ["-i", src, "-codec:a", "vorbis", "-strict", "-2", "-q:a", "5", "-y", dest])
      File.rm!(src)
    end)
  end

  defp check_prerequisite!(command) do
    unless System.find_executable(command) do
      raise "Required command '#{command}' not found in PATH"
    end
  end

  defp verify_data!(dir) do
    packet_path = Path.join(dir, @marker_file)

    unless File.exists?(packet_path) do
      raise "packet.001 not found after extraction — download may have failed"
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
