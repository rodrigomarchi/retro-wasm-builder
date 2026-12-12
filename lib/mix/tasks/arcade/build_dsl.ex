defmodule Mix.Tasks.Arcade.BuildDsl do
  @moduledoc """
  Builds the DSL PC — Damn Small Linux 4.11 RC2 on the v86 emulator, booting
  its official CD — into `priv/static/arcade/dsl/`:

  1. download the CD and the kernel source the project publishes, each
     checked by SHA-256 (`Dsl.Release`), into `tmp/dsl/`;
  2. put the v86 engine (`Pc.Engine`) and our SeaBIOS build (`Pc.Seabios`)
     beside it, the CD named by its hash so a new build is never served from
     an old cache;
  3. write the page (`Pc.Page`), the machine's settings and the source.

  The CD ships unmodified: its boot prompt waits its own half minute (Enter
  skips it) and the closed Atheros module stays on it, as published.

  The licence file is `mix arcade.licenses dsl`
  (`priv/licenses/games/dsl.txt` + v86 + SeaBIOS).
  """

  alias Mix.Tasks.Arcade.Dos.{Fetch, SourceIndex}
  alias Mix.Tasks.Arcade.Dsl.Release
  alias Mix.Tasks.Arcade.Pc.{Engine, Page, Seabios}

  @cache "tmp/dsl"
  @machine %{memory_mb: 256, vga_memory_mb: 8, acpi: false}

  @spec build(String.t()) :: :ok
  def build(arcade_dir) do
    check_prerequisites!(~w(curl docker))
    game = Path.join(arcade_dir, "dsl")

    IO.puts("  Fetching Damn Small Linux #{Release.version()} (CD and kernel source)...")
    iso = Path.join(@cache, Release.iso().name)
    Fetch.fetch!(Release.iso().url, iso, Release.iso().sha256)

    for source <- Release.sources(),
        do: Fetch.fetch!(source.url, Path.join(@cache, source.name), source.sha256)

    IO.puts("  Engine and BIOS...")
    File.rm_rf!(game)
    Engine.install!(Path.join(@cache, "cache"), game)
    seabios = Path.join(@cache, "seabios")
    Seabios.build!(seabios)

    for bin <- ~w(seabios.bin vgabios.bin),
        do: File.cp!(Path.join(seabios, bin), Path.join(game, bin))

    cd = cd_name(Release.iso().sha256)
    File.cp!(iso, Path.join(game, cd))
    disk = %{url: cd, size: File.stat!(iso).size}

    machine = Map.merge(@machine, %{disk: disk, version: Release.version()})
    File.write!(Path.join(game, "machine.json"), JSON.encode!(machine))
    File.write!(Path.join(game, "index.html"), page(machine))

    IO.puts("  Source...")
    publish_sources!(Path.join(game, "source"), seabios)
    :ok
  end

  @doc "The page, with the CD and the machine baked in."
  @spec page(map()) :: String.t()
  def page(machine), do: Page.render(:dsl, machine)

  @doc "The CD's name on the static host: its hash, so caches never mix builds."
  @spec cd_name(String.t()) :: String.t()
  def cd_name(sha256), do: "dsl-#{binary_part(sha256, 0, 8)}.iso"

  defp publish_sources!(dir, seabios) do
    File.mkdir_p!(dir)

    own =
      for source <- Release.sources(),
          do: {Path.join(@cache, source.name), source.what}

    entries =
      for {path, what} <-
            own ++
              [
                {Path.join(seabios, "seabios-#{Seabios.release()}.tar.gz"),
                 "SeaBIOS #{Seabios.release()} (commit #{Seabios.commit()}), as built"},
                {Path.join(seabios, "seabios.config"), "v86's SeaBIOS configuration, as built"}
              ] do
        File.cp!(path, Path.join(dir, Path.basename(path)))
        %{file: Path.basename(path), what: what, sha256: Fetch.sha256_file(path)}
      end

    File.write!(Path.join(dir, "index.html"), SourceIndex.html(entries))
  end

  defp check_prerequisites!(tools) do
    missing = Enum.reject(tools, &System.find_executable/1)
    if missing != [], do: raise("DSL build needs: #{Enum.join(missing, ", ")}")
  end
end
