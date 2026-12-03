defmodule Mix.Tasks.Arcade.GameData.Freedoom do
  @moduledoc "Downloads Freedoom WADs (freedoom1.wad, freedoom2.wad) from the release zip."

  @freedoom_zip "https://github.com/freedoom/freedoom/releases/download/v0.13.0/freedoom-0.13.0.zip"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    wads = wad_files()
    existing = Enum.filter(wads, &File.exists?(Path.join(dest_dir, &1)))

    if length(existing) == length(wads) do
      IO.puts("    freedoom WADs — already exist, skipping")
    else
      tmpdir = Path.join(System.tmp_dir!(), "freedoom_#{System.unique_integer([:positive])}")

      try do
        File.mkdir_p!(tmpdir)
        zip_path = Path.join(tmpdir, "freedoom.zip")

        IO.puts("    Downloading Freedoom v0.13.0...")
        download_file!(@freedoom_zip, zip_path)

        IO.puts("    Extracting WADs...")
        extract_args = Enum.flat_map(wads, &["freedoom-0.13.0/#{&1}"])

        cmd!("unzip", ["-o", zip_path | extract_args] ++ ["-d", tmpdir], cd: tmpdir)

        extracted_dir = Path.join(tmpdir, "freedoom-0.13.0")

        for wad <- wads do
          src = Path.join(extracted_dir, wad)
          dst = Path.join(dest_dir, wad)

          if File.exists?(src) do
            File.cp!(src, dst)
            IO.puts("    #{wad} (#{format_size(File.stat!(dst).size)})")
          else
            raise "#{wad} not found in Freedoom zip at #{src}"
          end
        end
      after
        File.rm_rf!(tmpdir)
      end
    end

    :ok
  end

  @spec wad_files() :: [String.t()]
  def wad_files, do: ["freedoom1.wad", "freedoom2.wad"]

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
