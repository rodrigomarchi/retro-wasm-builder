defmodule Mix.Tasks.Arcade.GameData.LibreQuake do
  @moduledoc """
  Downloads LibreQuake game data into `id1/`: its two pak files, the loose
  configs its quake.rc executes (style_fte_modern.cfg and the other styles)
  and its soundtrack (`music/track*.ogg`, which FTEQW plays). The
  deathmatch-only maps and the docs in the release are left out.
  """

  @librequake_url "https://github.com/lavenderdotpet/LibreQuake/releases/download/v0.09-beta/full.zip"

  @spec download(String.t()) :: :ok
  def download(dest_dir) do
    id1_dir = Path.join(dest_dir, "id1")
    pak0 = Path.join(id1_dir, "pak0.pak")

    if File.exists?(pak0) do
      IO.puts("    id1/pak0.pak — already exists, skipping")
    else
      tmpdir = Path.join(System.tmp_dir!(), "librequake_#{System.unique_integer([:positive])}")

      try do
        File.mkdir_p!(tmpdir)
        zip_path = Path.join(tmpdir, "librequake.zip")

        IO.puts("    Downloading LibreQuake v0.09-beta...")
        download_file!(@librequake_url, zip_path)

        IO.puts("    Extracting LibreQuake data...")
        cmd!("unzip", ["-o", zip_path, "-d", tmpdir], cd: tmpdir)

        extracted_id1 = Path.join([tmpdir, "full", "id1"])

        unless File.dir?(extracted_id1) do
          raise "full/id1/ directory not found in LibreQuake archive. Contents: #{inspect(File.ls!(tmpdir))}"
        end

        data = extracted_id1 |> Path.join("*.{pak,cfg}") |> Path.wildcard()
        music = extracted_id1 |> Path.join("music/*.ogg") |> Path.wildcard()

        for src <- data ++ music do
          dst = Path.join(id1_dir, Path.relative_to(src, extracted_id1))
          File.mkdir_p!(Path.dirname(dst))
          File.cp!(src, dst)

          IO.puts(
            "    id1/#{Path.relative_to(src, extracted_id1)} (#{format_size(File.stat!(dst).size)})"
          )
        end
      after
        File.rm_rf!(tmpdir)
      end
    end

    :ok
  end

  @doc """
  The FTEQW command line baked into the LibreQuake page: it executes
  `web_cfg/0` after LibreQuake's own config.
  """
  @spec args() :: [String.t()]
  def args, do: ["+exec", "rhc_web.cfg"]

  @doc """
  The config the page adds as `id1/rhc_web.cfg`, so the touch pad's keys do
  what its labels say. LibreQuake's default.cfg is WASD plus mouse look, with
  the arrows choosing weapons, CTRL swimming down, ENTER opening the chat and
  no key that turns; the pad (and a keyboard without a mouse) needs the
  arrows to walk and turn and CTRL to fire. `cl_run 1` runs by default, so
  SHIFT walks, as the pad's Walk button says.
  """
  @spec web_cfg() :: String.t()
  def web_cfg do
    """
    bind UPARROW "+forward"
    bind DOWNARROW "+back"
    bind LEFTARROW "+left"
    bind RIGHTARROW "+right"
    bind CTRL "+attack"
    bind ENTER ""
    cl_run 1
    """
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
