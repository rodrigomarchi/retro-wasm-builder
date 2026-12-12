defmodule Mix.Tasks.Arcade.BuildKolibrios do
  @moduledoc """
  Builds the KolibriOS PC — KolibriOS on the v86 emulator, booting its
  official floppy — into `priv/static/arcade/kolibrios/`:

  1. download the official English floppy build and the source of the same
     commit, each checked by SHA-256 (`Kolibrios.Release`), into
     `tmp/kolibrios/`, unpack the floppy (checked again) and take off it the
     few files no licence lets us share (`Kolibrios.Floppy`);
  2. put the v86 engine (`Pc.Engine`) and our SeaBIOS build (`Pc.Seabios`)
     beside it, the floppy named by its hash so a new build is never served
     from an old cache;
  3. write the page (`Pc.Page`), the machine's settings and the source.

  No install and no saved state: the floppy is 1.44 MB and boots to its
  desktop in seconds, as v86's own demo profile shows it.

  The licence file is `mix arcade.licenses kolibrios`
  (`priv/licenses/games/kolibrios.txt` + v86 + SeaBIOS).
  """

  alias Mix.Tasks.Arcade.Dos.{Fetch, SourceIndex}
  alias Mix.Tasks.Arcade.Kolibrios.{Floppy, Release}
  alias Mix.Tasks.Arcade.Pc.{Engine, Page, Seabios}

  @cache "tmp/kolibrios"
  @machine %{memory_mb: 128, vga_memory_mb: 8, acpi: false}

  @spec build(String.t()) :: :ok
  def build(arcade_dir) do
    check_prerequisites!(~w(curl 7z mdel mcopy docker))
    game = Path.join(arcade_dir, "kolibrios")

    IO.puts("  Fetching KolibriOS #{Release.version()} (floppy and source)...")
    image = fetch_image!()
    source = Path.join(@cache, Release.source_name())
    Fetch.fetch!(Release.source_url(), source, Release.source_sha256())

    IO.puts("  Engine and BIOS...")
    File.rm_rf!(game)
    Engine.install!(Path.join(@cache, "cache"), game)
    seabios = Path.join(@cache, "seabios")
    Seabios.build!(seabios)

    for bin <- ~w(seabios.bin vgabios.bin),
        do: File.cp!(Path.join(seabios, bin), Path.join(game, bin))

    shipped = Path.join(@cache, "kolibri-shipped.img")
    Floppy.remaster!(image, shipped)
    floppy = floppy_name(Fetch.sha256_file(shipped))
    File.cp!(shipped, Path.join(game, floppy))
    disk = %{url: floppy, size: File.stat!(shipped).size}

    machine = Map.merge(@machine, %{disk: disk, version: Release.version()})
    File.write!(Path.join(game, "machine.json"), JSON.encode!(machine))
    File.write!(Path.join(game, "index.html"), page(machine))

    IO.puts("  Source...")
    publish_sources!(Path.join(game, "source"), source, seabios)
    :ok
  end

  @doc "The page, with the floppy and the machine baked in."
  @spec page(map()) :: String.t()
  def page(machine), do: Page.render(:kolibrios, machine)

  @doc "The floppy's name on the static host: its hash, so caches never mix builds."
  @spec floppy_name(String.t()) :: String.t()
  def floppy_name(sha256), do: "kolibri-#{binary_part(sha256, 0, 8)}.img"

  defp fetch_image! do
    archive = Path.join(@cache, Path.basename(Release.image_7z_url()))
    Fetch.fetch!(Release.image_7z_url(), archive, Release.image_7z_sha256())
    image = Path.join(@cache, Release.image_name())

    unless File.regular?(image) and Fetch.sha256_file(image) == Release.image_sha256() do
      {_, 0} = System.cmd("7z", ["x", "-y", "-o#{@cache}", archive, Release.image_name()])
    end

    actual = Fetch.sha256_file(image)

    if actual != Release.image_sha256(),
      do: raise("#{image}: SHA-256 #{actual}, expected #{Release.image_sha256()}")

    image
  end

  defp publish_sources!(dir, source, seabios) do
    File.mkdir_p!(dir)

    entries =
      for {path, what} <- [
            {source,
             "KolibriOS #{Release.version()} source (commit #{Release.commit()}), the build the floppy is"},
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
    if missing != [], do: raise("KolibriOS build needs: #{Enum.join(missing, ", ")}")
  end
end
