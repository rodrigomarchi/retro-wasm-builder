defmodule Mix.Tasks.Arcade.GameData.Freedm do
  @moduledoc "Downloads FreeDM WAD (freedm.wad) from the separate release zip."

  @freedm_zip "https://github.com/freedoom/freedoom/releases/download/v0.13.0/freedm-0.13.0.zip"

  @doc """
  The engine command line baked into the FreeDM page.

  `-warp 1` starts on MAP01: FreeDM's attract demo stops the engine
  ("G_CheckSpot: unexpected angle") before the title screen, leaving the page
  black.
  """
  @spec args() :: [String.t()]
  def args, do: ["-warp", "1"]

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    dest = Path.join(dest_dir, "freedm.wad")

    if File.exists?(dest) do
      IO.puts("    freedm.wad — already exists, skipping")
    else
      tmpdir = Path.join(System.tmp_dir!(), "freedm_#{System.unique_integer([:positive])}")

      try do
        File.mkdir_p!(tmpdir)
        zip_path = Path.join(tmpdir, "freedm.zip")

        IO.puts("    Downloading FreeDM v0.13.0...")
        download_file!(@freedm_zip, zip_path)

        IO.puts("    Extracting freedm.wad...")
        cmd!("unzip", ["-o", zip_path, "freedm-0.13.0/freedm.wad", "-d", tmpdir], cd: tmpdir)

        src = Path.join([tmpdir, "freedm-0.13.0", "freedm.wad"])

        if File.exists?(src) do
          File.cp!(src, dest)
          IO.puts("    freedm.wad (#{format_size(File.stat!(dest).size)})")
        else
          raise "freedm.wad not found in FreeDM zip"
        end
      after
        File.rm_rf!(tmpdir)
      end
    end

    :ok
  end

  @spec wad_files() :: [String.t()]
  def wad_files, do: ["freedm.wad"]

  defp download_file!(url, dest) do
    case System.cmd(
           "curl",
           ["-fsSL", "-o", dest, "--retry", "3", "--retry-all-errors", "-L", url],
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
