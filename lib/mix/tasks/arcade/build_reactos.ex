defmodule Mix.Tasks.Arcade.BuildReactos do
  @moduledoc """
  Builds the ReactOS PC — ReactOS on the v86 emulator, opening at its
  desktop — into `priv/static/arcade/reactos/`:

  1. download the official boot CD and the source archive of the same
     release, each checked by SHA-256 (`Reactos.Release`), into
     `tmp/reactos/`;
  2. remaster the CD for an unattended setup and install ReactOS in v86 on
     an empty disk (`Reactos.Setup`, `scripts/reactos_install.mjs`) —
     about three minutes, cached by everything that goes into it;
  3. split the disk into zstd parts in a folder named by its hash
     (`Pc.Chunks`), and put the v86 engine (`Pc.Engine`) and our SeaBIOS
     build (`Pc.Seabios`) beside it;
  4. boot it once and save the emulator's state at the desktop
     (`scripts/reactos_state.mjs`), so the page opens there;
  5. write the page (`Pc.Page`), the machine's settings and the source.

  The licence file is `mix arcade.licenses reactos`
  (`priv/licenses/games/reactos.txt` + v86 + SeaBIOS).
  """

  alias Mix.Tasks.Arcade.Dos.{Fetch, SourceIndex}
  alias Mix.Tasks.Arcade.Pc.{Chunks, Engine, Page, Seabios}
  alias Mix.Tasks.Arcade.Reactos.{Release, Setup}

  @cache "tmp/reactos"
  @priv "priv/reactos"
  @chunk_size 262_144
  @disk_mb 1024
  # The machine the page and the state builder both start: ReactOS wants
  # ACPI; COM2 (uart1) is where the installed system signals.
  @machine %{memory_mb: 512, vga_memory_mb: 8, acpi: true, uart1: true}

  @spec build(String.t()) :: :ok
  def build(arcade_dir) do
    check_prerequisites!(~w(curl unzip xorriso mcopy node docker))
    game = Path.join(arcade_dir, "reactos")

    IO.puts("  Fetching ReactOS #{Release.version()} (boot CD and source)...")
    iso = fetch_iso!()
    source = Path.join(@cache, Release.source_name())
    Fetch.fetch!(Release.source_url(), source, Release.source_sha256())

    IO.puts("  Engine and BIOS...")
    File.rm_rf!(game)
    Engine.install!(Path.join(@cache, "cache"), game)
    seabios = Path.join(@cache, "seabios")
    Seabios.build!(seabios)

    for bin <- ~w(seabios.bin vgabios.bin),
        do: File.cp!(Path.join(seabios, bin), Path.join(game, bin))

    image = installed_disk!(iso, game)

    dir = Chunks.dir_name(Fetch.sha256_file(image))
    %{size: size, parts: parts} = Chunks.split!(image, Path.join(game, dir), @chunk_size)
    IO.puts("  #{parts} parts of #{div(@chunk_size, 1024)} KiB in #{dir}/")
    disk = %{url: "#{dir}/hda.img.zst", size: size, chunk_size: @chunk_size}

    machine = Map.merge(@machine, %{disk: disk, version: Release.version()})
    File.write!(Path.join(game, "machine.json"), JSON.encode!(machine))

    state = saved_state!(game, image, dir)
    machine = Map.put(machine, :state, state)
    File.write!(Path.join(game, "machine.json"), JSON.encode!(machine))
    File.write!(Path.join(game, "index.html"), page(machine))

    IO.puts("  Source...")
    publish_sources!(Path.join(game, "source"), source, seabios)
    :ok
  end

  @doc "The page, with the disk, the saved state and the machine baked in."
  @spec page(map()) :: String.t()
  def page(machine), do: Page.render(:reactos, machine)

  @doc """
  The key of an install: everything that changes what Setup writes — the CD,
  our setup files, the engine and the install script.
  """
  @spec install_key() :: String.t()
  def install_key do
    [
      Release.iso_zip_sha256(),
      File.read!(Path.join(@priv, "unattend.inf")),
      File.read!(Path.join(@priv, "RHCSTATE.CMD")),
      File.read!("scripts/reactos_install.mjs"),
      Engine.version(),
      Integer.to_string(@disk_mb)
    ]
    |> Enum.join("\0")
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> binary_part(0, 12)
  end

  defp fetch_iso! do
    zip = Path.join(@cache, Path.basename(Release.iso_zip_url()))
    Fetch.fetch!(Release.iso_zip_url(), zip, Release.iso_zip_sha256())
    iso = Path.join(@cache, Release.iso_name())

    unless File.regular?(iso) do
      {_, 0} = System.cmd("unzip", ["-o", "-q", zip, Release.iso_name(), "-d", @cache])
    end

    iso
  end

  defp installed_disk!(iso, engine_dir) do
    image = Path.join(@cache, "installed-#{install_key()}.img")

    if File.regular?(image) do
      IO.puts("  Installed disk cached (#{Path.basename(image)})")
    else
      IO.puts("  Remastering the CD and installing ReactOS in v86 (a few minutes)...")
      cd = Path.join(@cache, "reactos-unattended.iso")
      Setup.remaster!(iso, cd, Path.join(@cache, "cd"))
      partial = image <> ".partial"
      Setup.install!(engine_dir, cd, partial, @disk_mb)
      File.rename!(partial, image)
    end

    image
  end

  # The state is named by the disk's folder and the engine's version: a state
  # restored over another disk or another engine would not run.
  defp saved_state!(game, image, dir) do
    name = "state-#{String.replace_prefix(dir, "disk-", "")}-v86-#{Engine.version()}.bin.zst"
    cached = Path.join(@cache, name)

    unless File.regular?(cached) do
      IO.puts("  Booting once to save the state at the desktop...")

      args =
        ~w(scripts/reactos_state.mjs --game #{game} --disk #{image} --out #{cached}.partial)

      case System.cmd("node", args, stderr_to_stdout: true) do
        {_, 0} -> File.rename!(cached <> ".partial", cached)
        {log, code} -> raise "saving the state failed (node exit #{code}):\n#{log}"
      end
    end

    File.cp!(cached, Path.join(game, name))
    name
  end

  defp publish_sources!(dir, source, seabios) do
    File.mkdir_p!(dir)

    entries =
      for {path, what} <- [
            {source,
             "ReactOS #{Release.version()} source (commit #{Release.commit()}), the release installed"},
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
    if missing != [], do: raise("ReactOS build needs: #{Enum.join(missing, ", ")}")
  end
end
