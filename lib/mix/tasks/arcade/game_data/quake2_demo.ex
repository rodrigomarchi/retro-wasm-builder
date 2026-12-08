defmodule Mix.Tasks.Arcade.GameData.Quake2Demo do
  @moduledoc "Downloads Quake II demo pak0.pak from the official archive."

  @quake2_demo_url "https://raw.githubusercontent.com/Jason2Brownlee/Quake2OfficialArchive/main/bin/q2-314-demo-x86.exe"
  @demo_exe_sha256 "7ace5a43983f10d6bdc9d9b6e17a1032ba6223118d389bd170df89b945a04a1e"
  @pak0_sha256 "cae257182f34d3913f3d663e1d7cf865d668feda6af393d4ecf3e9e408b48d09"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    baseq2_dir = Path.join(dest_dir, "baseq2")
    File.mkdir_p!(baseq2_dir)
    dest = Path.join(baseq2_dir, "pak0.pak")

    if File.exists?(dest) do
      IO.puts("    pak0.pak — already exists, skipping")
    else
      IO.puts("    Downloading Quake II demo pak0.pak...")
      IO.puts("    (Extracting from q2-314-demo-x86.exe via Quake2OfficialArchive)")

      check_prerequisites!(["curl", "7z"])

      tmpdir = Path.join(System.tmp_dir!(), "quake2_data_#{System.unique_integer([:positive])}")

      try do
        File.mkdir_p!(tmpdir)
        exe_path = Path.join(tmpdir, "q2-314-demo-x86.exe")
        download_file!(@quake2_demo_url, exe_path)
        verify_sha256!(exe_path, @demo_exe_sha256)

        IO.puts("    Extracting q2-314-demo-x86.exe...")
        cmd!("7z", ["x", "-y", exe_path, "-o#{tmpdir}"], cd: tmpdir)

        # The demo exe extracts to Install/Data/baseq2/pak0.pak (or similar structure)
        pak_file = find_file_recursive(tmpdir, "pak0.pak")

        if pak_file do
          verify_sha256!(pak_file, @pak0_sha256)
          File.cp!(pak_file, dest)
          IO.puts("    pak0.pak (#{format_size(File.stat!(dest).size)})")
        else
          raise "pak0.pak not found in q2-314-demo-x86.exe. Contents: #{inspect(list_recursive(tmpdir))}"
        end
      after
        File.rm_rf!(tmpdir)
      end
    end

    :ok
  end

  @spec data_dirs() :: [String.t()]
  def data_dirs, do: ["baseq2"]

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

  defp list_recursive(dir) do
    case File.ls(dir) do
      {:ok, entries} -> Enum.flat_map(entries, &list_entry(dir, &1))
      {:error, _} -> []
    end
  end

  defp list_entry(dir, entry) do
    path = Path.join(dir, entry)

    if File.dir?(path) do
      [entry <> "/"] ++ Enum.map(list_recursive(path), &(entry <> "/" <> &1))
    else
      [entry]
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

  defp verify_sha256!(path, expected) do
    actual =
      path |> File.read!() |> then(&:crypto.hash(:sha256, &1)) |> Base.encode16(case: :lower)

    unless actual == expected do
      raise "Quake II demo checksum mismatch for #{Path.basename(path)}: expected #{expected}, got #{actual}"
    end
  end
end
