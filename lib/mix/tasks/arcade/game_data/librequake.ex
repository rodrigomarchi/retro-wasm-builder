defmodule Mix.Tasks.Arcade.GameData.LibreQuake do
  @moduledoc "Downloads LibreQuake game data (lq1/ directory with pak files)."

  @librequake_url "https://github.com/lavenderdotpet/LibreQuake/releases/download/v0.09-beta/full.zip"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    lq1_dir = Path.join(dest_dir, "lq1")
    pak0 = Path.join(lq1_dir, "pak0.pak")

    if File.exists?(pak0) do
      IO.puts("    lq1/pak0.pak — already exists, skipping")
    else
      tmpdir = Path.join(System.tmp_dir!(), "librequake_#{System.unique_integer([:positive])}")

      try do
        File.mkdir_p!(tmpdir)
        zip_path = Path.join(tmpdir, "librequake.zip")

        IO.puts("    Downloading LibreQuake v0.09-beta...")
        download_file!(@librequake_url, zip_path)

        IO.puts("    Extracting LibreQuake data...")
        cmd!("unzip", ["-o", zip_path, "-d", tmpdir], cd: tmpdir)

        # The zip contains full/id1/ with pak files — we copy to lq1/
        extracted_id1 = Path.join([tmpdir, "full", "id1"])

        unless File.dir?(extracted_id1) do
          raise "full/id1/ directory not found in LibreQuake archive. Contents: #{inspect(File.ls!(tmpdir))}"
        end

        File.mkdir_p!(lq1_dir)

        # Copy only .pak files and .cfg files (skip docs/branding)
        for entry <- File.ls!(extracted_id1),
            Path.extname(entry) in [".pak", ".cfg"] do
          src = Path.join(extracted_id1, entry)
          dst = Path.join(lq1_dir, entry)

          unless File.dir?(src) do
            File.cp!(src, dst)
            IO.puts("    lq1/#{entry} (#{format_size(File.stat!(dst).size)})")
          end
        end
      after
        File.rm_rf!(tmpdir)
      end
    end

    :ok
  end

  @doc """
  The engine command line baked into the LibreQuake page.

  - `-game lq1`: the data lives in lq1/ (a gamedir of its own, so its
    config.cfg and saves don't mix with Quake shareware's id1/ on the same
    origin); without it Qwasm finds no gfx.wad.
  - `-heapsize 65536`: Qwasm's default 16 MB hunk can't hold LibreQuake's
    maps ("Hunk_Alloc: failed"); 32 MB loads the largest that run, 64 MB is
    the margin.
  - `+map start`: skips quake.rc's attract demos — demo1 (lq_e1m4) and demo2
    (lq_e2m5) are maps past Qwasm's vanilla limits and crash it before the
    menu shows. start.bsp is LibreQuake's skill-select hub.
  """
  @spec args() :: [String.t()]
  def args, do: ["-game", "lq1", "-heapsize", "65536", "+map", "start"]

  @spec data_dirs() :: [String.t()]
  def data_dirs, do: ["lq1"]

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
