defmodule Mix.Tasks.Arcade.GameData.HalfLifeUplink do
  @moduledoc "Downloads Half-Life: Uplink demo data (valve.zip) from archive.org."

  @uplink_url "https://archive.org/download/hl_shareware_data/valve/uplink.zip"

  # Minimum expected size for the Uplink demo (~47 MB)
  @min_size_bytes 40_000_000

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    marker = Path.join(dest_dir, "valve.zip")

    if File.exists?(marker) do
      IO.puts("    HL Uplink data — already exists, skipping")
    else
      zip_dest = Path.join(dest_dir, "valve.zip")
      IO.puts("    Downloading Half-Life: Uplink demo...")
      download_file!(@uplink_url, zip_dest)

      verify_size!(zip_dest)

      size = File.stat!(zip_dest).size
      IO.puts("    Half-Life Uplink data (#{format_size(size)})")
    end

    :ok
  end

  defp verify_size!(path) do
    %{size: size} = File.stat!(path)

    if size < @min_size_bytes do
      File.rm(path)

      raise "Half-Life Uplink download appears incomplete: #{format_size(size)} " <>
              "(expected >#{format_size(@min_size_bytes)})"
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

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
