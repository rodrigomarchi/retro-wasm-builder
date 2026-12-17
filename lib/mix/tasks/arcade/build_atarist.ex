defmodule Mix.Tasks.Arcade.BuildAtarist do
  @moduledoc """
  Builds the Atari ST PC — EmuTOS on EstyJS, an Atari ST emulator in
  JavaScript — into `priv/static/arcade/atarist/`:

  1. download EstyJS at its commit, EmuTOS's source and every program, each
     checked by SHA-256 (`Atarist.Release`), into `tmp/atarist/`;
  2. copy EstyJS's emulator scripts and the EmuTOS ROM it ships (checked to
     be EmuTOS 1.4's own image);
  3. put each program on a 720 KB floppy of its own, with mtools, in the AUTO
     folder TOS runs at boot — or copy its author's disk as it is — named by
     its hash;
  4. write the page (`Pc.Page`) with the disks, and the sources: EstyJS's,
     EmuTOS's, and the source each AGPL program ships with.

  The licence file is `mix arcade.licenses atarist`.
  """

  alias Mix.Tasks.Arcade.Atarist.Release
  alias Mix.Tasks.Arcade.Dos.{Fetch, SourceIndex}
  alias Mix.Tasks.Arcade.Pc.Page

  @cache "tmp/atarist"

  @spec build(String.t()) :: :ok
  def build(arcade_dir) do
    check_prerequisites!(~w(curl tar unzip mformat mcopy mmd))
    game = Path.join(arcade_dir, "atarist")
    cache = Path.expand(@cache)

    IO.puts("  Fetching EstyJS, EmuTOS #{Release.emutos()} and the programs...")
    estyjs = Path.join(cache, Release.estyjs_source_name())
    Fetch.fetch!(Release.estyjs_url(), estyjs, Release.estyjs_sha256())
    emutos = Path.join(cache, Path.basename(Release.emutos_src_url()))
    Fetch.fetch!(Release.emutos_src_url(), emutos, Release.emutos_src_sha256())

    File.rm_rf!(game)
    File.mkdir_p!(game)
    install_estyjs!(estyjs, Path.join(cache, "estyjs"), game)

    IO.puts("  Disks...")
    work = Path.join(cache, "work")
    File.rm_rf!(work)
    File.mkdir_p!(work)

    {disks, sources} =
      Release.programs()
      |> Enum.map(&disk!(&1, cache, work, game))
      |> Enum.unzip()

    machine = %{emutos: Release.emutos(), disks: disks}
    File.write!(Path.join(game, "machine.json"), JSON.encode!(machine))
    File.write!(Path.join(game, "index.html"), page(machine))

    IO.puts("  Source...")

    publish_sources!(Path.join(game, "source"), [estyjs, emutos | Enum.reject(sources, &is_nil/1)])

    :ok
  end

  @doc "The page, with the disks baked in."
  @spec page(map()) :: String.t()
  def page(machine), do: Page.render(:atarist, machine)

  @doc "A disk's name on the static host: the program and its hash."
  @spec disk_name(String.t(), String.t()) :: String.t()
  def disk_name(id, sha256), do: "#{id}-#{binary_part(sha256, 0, 8)}.st"

  # EstyJS's emulator scripts and its ROM; the page is ours.
  defp install_estyjs!(tarball, dir, game) do
    File.rm_rf!(dir)
    File.mkdir_p!(dir)
    {_, 0} = System.cmd("tar", ["xzf", tarball, "-C", dir])
    [tree] = Path.wildcard(Path.join(dir, "EstyJS-*"))
    rom = Path.join(tree, "etos256us.img")
    actual = Fetch.sha256_file(rom)

    if actual != Release.rom_sha256(),
      do: raise("etos256us.img is not EmuTOS #{Release.emutos()}'s")

    File.cp_r!(Path.join(tree, "estyjs"), Path.join(game, "estyjs"))
    File.cp!(rom, Path.join(game, "etos256us.img"))
    File.cp!(Path.join(tree, "LICENSE"), Path.join(game, "LICENSE.estyjs"))
  end

  defp disk!(program, cache, work, game) do
    download = Path.join([cache, "dl", program.id <> Path.extname(URI.parse(program.url).path)])
    Fetch.fetch!(program.url, download, program.sha256)
    dir = Path.join(work, program.id)
    File.mkdir_p!(dir)

    if String.ends_with?(download, ".zip"),
      do: {_, 0} = System.cmd("unzip", ["-o", "-q", download, "-d", dir])

    image = Path.join(work, program.id <> ".st")
    lay!(program.take, download, dir, image, program.id)
    name = disk_name(program.id, Fetch.sha256_file(image))
    File.cp!(image, Path.join(game, name))

    source = if program[:source], do: Path.join(dir, program.source)

    disk = %{id: program.id, name: program.name, url: name}
    disk = if program[:keys], do: Map.put(disk, :keys, to_string(program.keys)), else: disk
    {disk, source && rename_source(source, program.id)}
  end

  defp rename_source(path, id) do
    named = Path.join(Path.dirname(path), "#{id}-src.zip")
    File.cp!(path, named)
    named
  end

  defp lay!({:auto, path}, _download, dir, image, label),
    do: auto_disk!(image, label, Path.join(dir, path))

  defp lay!({:auto_file, name}, download, dir, image, label) do
    program = Path.join(dir, name)
    File.cp!(download, program)
    auto_disk!(image, label, program)
  end

  defp lay!({:disk, in_zip}, _download, dir, image, _label),
    do: File.cp!(Path.join(dir, in_zip), image)

  # An author's disk whose program waits on the desktop: its files on a new
  # disk, unchanged, with the program also in AUTO so it starts at boot.
  defp lay!({:disk_auto, in_zip, program}, _download, dir, image, label) do
    files = Path.join(dir, "files")
    File.mkdir_p!(files)
    mtools!("mcopy", ["-s", "-i", Path.join(dir, in_zip), "::/", files])
    blank!(image, label)

    for file <- File.ls!(files),
        do: mtools!("mcopy", ["-s", "-i", image, Path.join(files, file), "::/"])

    mtools!("mmd", ["-i", image, "::/AUTO"])
    mtools!("mcopy", ["-i", image, Path.join(files, program), "::/AUTO/"])
  end

  defp auto_disk!(image, label, program) do
    blank!(image, label)
    mtools!("mmd", ["-i", image, "::/AUTO"])
    mtools!("mcopy", ["-i", image, program, "::/AUTO/"])
  end

  # A blank 720 KB floppy, as TOS reads them.
  defp blank!(image, label) do
    File.write!(image, :binary.copy(<<0>>, 737_280))

    mtools!("mformat", [
      "-i",
      image,
      "-f",
      "720",
      "-N",
      "52484321",
      "-v",
      label |> String.upcase() |> String.slice(0, 8),
      "::"
    ])
  end

  # Some authors' disks carry a media byte mtools questions: their files are
  # read regardless. A fixed serial and clock make the same disks every build.
  defp mtools!(tool, args) do
    env = [{"MTOOLS_SKIP_CHECK", "1"}, {"SOURCE_DATE_EPOCH", "946684800"}]

    case System.cmd(tool, args, stderr_to_stdout: true, env: env) do
      {_, 0} -> :ok
      {out, code} -> raise "#{tool} #{Enum.join(args, " ")} failed (#{code}): #{out}"
    end
  end

  defp publish_sources!(dir, files) do
    File.mkdir_p!(dir)

    entries =
      for path <- files do
        File.cp!(path, Path.join(dir, Path.basename(path)))

        %{
          file: Path.basename(path),
          what: describe(Path.basename(path)),
          sha256: Fetch.sha256_file(path)
        }
      end

    File.write!(Path.join(dir, "index.html"), SourceIndex.html(entries))
  end

  defp describe("EstyJS-" <> _), do: "EstyJS (commit #{Release.estyjs_commit()}), the emulator"
  defp describe("emutos-src-" <> _), do: "EmuTOS #{Release.emutos()} source, the TOS the PC boots"

  defp describe(name),
    do: "#{String.replace_suffix(name, "-src.zip", "")}: its author's source, as published (AGPL)"

  defp check_prerequisites!(tools) do
    missing = Enum.reject(tools, &System.find_executable/1)
    if missing != [], do: raise("Atari ST build needs: #{Enum.join(missing, ", ")}")
  end
end
