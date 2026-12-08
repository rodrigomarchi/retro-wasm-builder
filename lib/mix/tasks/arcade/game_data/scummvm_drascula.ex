defmodule Mix.Tasks.Arcade.GameData.ScummvmDrascula do
  @moduledoc """
  Downloads Drascula: The Vampire Strikes Back game data from ScummVM extras.

  Two archives, each checked by SHA-256: the English game (~31 MB: Packet.001,
  the manual drascula.doc and its readme) and the music pack (~28 MB of MP3
  tracks, its own readme and changelog). The English game has no voices; the
  pack adds its musical score.

  Both readmes carry the licence, which asks for them to be left intact. They
  share a name, so the music pack's readme and changelog are kept beside the
  game's as `music-pack-readme.txt` and `music-pack-changelog.txt`, unchanged.

  The ScummVM HTTP filesystem is case-sensitive and the Drascula engine expects
  lowercase filenames (packet.001, track01.ogg, etc.), so the game's files are
  lowercased. Track filenames are zero-padded (track1 → track01) and converted
  from MP3 to Ogg Vorbis — the ScummVM WASM binary has Vorbis but not libmad
  (MP3). That is a modified version: licence point 4 allows it with a prominent
  notice, written to `MODIFIED.txt` beside the files.
  """

  @base_url "https://downloads.scummvm.org/frs/extras/Drascula_%20The%20Vampire%20Strikes%20Back/drascula-1.0.zip"
  @audio_url "https://downloads.scummvm.org/frs/extras/Drascula_%20The%20Vampire%20Strikes%20Back/drascula-audio-mp3-2.0.zip"
  @base_sha256 "b731f6cb5a22ba8b4c3b3362f570b9a10a67b6cb0b395394b19a94b36e4e42de"
  @audio_sha256 "32bdb6d5163e538ffe20f6320e20e0b24050823be516775364be629ab1b52eee"
  @marker_file "packet.001"

  @modified_notice """
  MODIFIED VERSION OF DRASCULA: THE VAMPIRE STRIKES BACK

  These files are a modified version of the freeware release, as licence
  point 4 of readme.txt allows:

    * the music pack's MP3 tracks are converted to Ogg Vorbis, and their names
      zero-padded (track1.mp3 becomes track01.ogg), because this ScummVM build
      plays Ogg Vorbis and not MP3;
    * file names are lowercased (Packet.001 becomes packet.001);
    * the music pack's readme.txt and changelog, which share their names with
      the game's, are kept as music-pack-readme.txt and music-pack-changelog.txt,
      unchanged.

  The game's data (packet.001) and both readmes are otherwise as released.
  drascula.dat is not part of the game: it is ScummVM's own engine data file.

  Sources:
  https://downloads.scummvm.org/frs/extras/Drascula_%20The%20Vampire%20Strikes%20Back/drascula-1.0.zip
  https://downloads.scummvm.org/frs/extras/Drascula_%20The%20Vampire%20Strikes%20Back/drascula-audio-mp3-2.0.zip
  """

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
      File.write!(Path.join(dest_dir, "MODIFIED.txt"), @modified_notice)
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
    verify_sha256!(zip_dest, @base_sha256)

    IO.puts("    Extracting base game data...")
    cmd!("unzip", ["-o", "-j", zip_dest, "-d", dest_dir])
    File.rm(zip_dest)
  end

  defp download_audio!(dest_dir) do
    IO.puts("    Downloading Drascula music pack...")
    zip_dest = Path.join(dest_dir, "drascula-audio.zip")
    download_file!(@audio_url, zip_dest)
    verify_sha256!(zip_dest, @audio_sha256)

    IO.puts("    Extracting music pack...")
    pack_dir = Path.join(dest_dir, "music-pack")
    cmd!("unzip", ["-o", "-j", zip_dest, "-d", pack_dir])
    File.rm(zip_dest)

    # Its readme and changelog would overwrite the game's readme: keep them under their own names.
    File.rename!(Path.join(pack_dir, "readme.txt"), Path.join(dest_dir, "music-pack-readme.txt"))

    File.rename!(
      Path.join(pack_dir, "changelog"),
      Path.join(dest_dir, "music-pack-changelog.txt")
    )

    pack_dir
    |> File.ls!()
    |> Enum.each(&File.rename!(Path.join(pack_dir, &1), Path.join(dest_dir, &1)))

    File.rmdir!(pack_dir)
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

  defp verify_sha256!(path, expected) do
    actual =
      path |> File.read!() |> then(&:crypto.hash(:sha256, &1)) |> Base.encode16(case: :lower)

    unless actual == expected do
      File.rm(path)
      raise "Drascula zip checksum mismatch: expected #{expected}, got #{actual}"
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
