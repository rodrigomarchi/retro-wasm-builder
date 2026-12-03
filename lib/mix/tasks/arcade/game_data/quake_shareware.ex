defmodule Mix.Tasks.Arcade.GameData.QuakeShareware do
  @moduledoc "Downloads Quake shareware pak0.pak from the official archive."

  @quake_zip_url "https://raw.githubusercontent.com/Jason2Brownlee/QuakeOfficialArchive/main/bin/quake106.zip"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    id1_dir = Path.join(dest_dir, "id1")
    File.mkdir_p!(id1_dir)
    dest = Path.join(id1_dir, "pak0.pak")

    if File.exists?(dest) do
      IO.puts("    pak0.pak — already exists, skipping")
    else
      IO.puts("    Downloading Quake shareware pak0.pak...")
      IO.puts("    (Extracting from quake106.zip via QuakeOfficialArchive)")

      check_prerequisites!(["curl", "7z"])

      tmpdir = Path.join(System.tmp_dir!(), "quake_data_#{System.unique_integer([:positive])}")

      try do
        File.mkdir_p!(tmpdir)
        zip_path = Path.join(tmpdir, "quake106.zip")
        download_file!(@quake_zip_url, zip_path)

        IO.puts("    Extracting quake106.zip...")
        cmd!("7z", ["x", "-y", zip_path, "-o#{tmpdir}"], cd: tmpdir)

        resource_file =
          [Path.join(tmpdir, "resource.1"), Path.join(tmpdir, "RESOURCE.1")]
          |> Enum.find(&File.exists?/1)

        unless resource_file do
          raise "resource.1 not found in quake106.zip. Contents: #{inspect(File.ls!(tmpdir))}"
        end

        IO.puts("    Extracting resource.1 (LHA archive)...")
        extract_dir = Path.join(tmpdir, "extracted")
        File.mkdir_p!(extract_dir)
        cmd!("7z", ["x", "-y", resource_file, "-o#{extract_dir}"], cd: extract_dir)

        pak_file = find_file_recursive(extract_dir, "pak0.pak")

        if pak_file do
          File.cp!(pak_file, dest)
          IO.puts("    pak0.pak (#{format_size(File.stat!(dest).size)})")
        else
          raise "pak0.pak not found in quake106.zip/resource.1"
        end
      after
        File.rm_rf!(tmpdir)
      end
    end

    :ok
  end

  @spec data_dirs() :: [String.t()]
  def data_dirs, do: ["id1"]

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

  defp check_prerequisites!(commands) do
    for cmd <- commands do
      case System.find_executable(cmd) do
        nil -> raise "Required command '#{cmd}' not found in PATH."
        _ -> :ok
      end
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
