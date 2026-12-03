defmodule Mix.Tasks.Arcade.GameData.ChexQuest do
  @moduledoc "Downloads Chex Quest WAD (chex.wad) from the Internet Archive."

  @chex_url "https://archive.org/download/chex-quest/Chex-Quest_DOS_EN.zip"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    dest = Path.join(dest_dir, "chex.wad")

    if File.exists?(dest) do
      IO.puts("    chex.wad — already exists, skipping")
    else
      tmpdir = Path.join(System.tmp_dir!(), "chex_#{System.unique_integer([:positive])}")

      try do
        File.mkdir_p!(tmpdir)
        zip_path = Path.join(tmpdir, "chex.zip")

        IO.puts("    Downloading Chex Quest...")
        download_file!(@chex_url, zip_path)

        IO.puts("    Extracting chex.wad...")
        cmd!("unzip", ["-o", zip_path, "-d", tmpdir], cd: tmpdir)

        wad_file = find_file_recursive(tmpdir, "chex.wad")

        if wad_file do
          File.cp!(wad_file, dest)
          IO.puts("    chex.wad (#{format_size(File.stat!(dest).size)})")
        else
          raise "chex.wad not found in Chex Quest archive"
        end
      after
        File.rm_rf!(tmpdir)
      end
    end

    :ok
  end

  @spec wad_files() :: [String.t()]
  def wad_files, do: ["chex.wad"]

  defp find_file_recursive(dir, target_name) do
    target_lower = String.downcase(target_name)

    dir
    |> File.ls!()
    |> Enum.reduce_while(nil, fn entry, _acc ->
      search_entry(Path.join(dir, entry), entry, target_lower, target_name)
    end)
  end

  defp search_entry(path, entry, target_lower, target_name) do
    cond do
      String.downcase(entry) == target_lower -> {:halt, path}
      File.dir?(path) -> search_subdir(path, target_name)
      true -> {:cont, nil}
    end
  end

  defp search_subdir(path, target_name) do
    case find_file_recursive(path, target_name) do
      nil -> {:cont, nil}
      found -> {:halt, found}
    end
  end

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
