defmodule Mix.Tasks.Arcade.GameData.DoomShareware do
  @moduledoc "Downloads DOOM 1 shareware WAD (doom1.wad)."

  @doom1_url "https://www.libsdl.org/projects/doom/data/doom1.wad.gz"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    dest = Path.join(dest_dir, "doom1.wad")

    if File.exists?(dest) do
      IO.puts("    doom1.wad — already exists, skipping")
    else
      gz_dest = dest <> ".gz"
      IO.puts("    Downloading DOOM1.WAD shareware...")
      download_file!(@doom1_url, gz_dest)
      cmd!("gunzip", ["-f", gz_dest], cd: dest_dir)

      unless File.exists?(dest) do
        raise "Failed to decompress doom1.wad.gz"
      end

      IO.puts("    doom1.wad (#{format_size(File.stat!(dest).size)})")
    end

    :ok
  end

  @spec wad_files() :: [String.t()]
  def wad_files, do: ["doom1.wad"]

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
