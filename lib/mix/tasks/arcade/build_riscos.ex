defmodule Mix.Tasks.Arcade.BuildRiscos do
  @moduledoc """
  Builds the RISC OS PC — RISC OS 5 on RPCEmu-WASM, a Risc PC emulator
  compiled to WebAssembly — into `priv/static/arcade/riscos/`:

  1. download RPCEmu-WASM's source, RISC OS Open's ROM and HardDisc4 images,
     coi-serviceworker and Qt's module sources, each checked
     (`Riscos.Release`), into `tmp/riscos/`;
  2. install the toolchain RPCEmu-WASM's README names — Emscripten 3.1.25
     (emsdk) and Qt 6.5.3 for WebAssembly, multi-threaded (aqtinstall) —
     cached in `tmp/riscos/toolchain`;
  3. lay the ROM where RPCEmu reads it and HardDisc4 as its HostFS disc
     (`scripts/riscos_hostfs.py`: RISC OS filetypes become `,ttt` names), turn
     the emulator's sound on, and build it as the README says (qmake, make),
     which packs ROM and disc into the program's data file;
  4. write the page (`Pc.Page`), with the folders the packer drops, and the
     sources: RPCEmu's and Qt's, which the PC links (GPL).

  The licence file is `mix arcade.licenses riscos`.
  """

  alias Mix.Tasks.Arcade.Dos.{Fetch, SourceIndex}
  alias Mix.Tasks.Arcade.Pc.Page
  alias Mix.Tasks.Arcade.Riscos.Release

  @cache "tmp/riscos"
  @outputs ~w(qtloader.js rpcemu-interpreter.js rpcemu-interpreter.wasm rpcemu-interpreter.data rpcemu-interpreter.worker.js)

  @spec build(String.t()) :: :ok
  def build(arcade_dir) do
    check_prerequisites!(~w(curl git python3 unzip tar make))
    game = Path.join(arcade_dir, "riscos")
    cache = Path.expand(@cache)

    IO.puts("  Fetching RPCEmu-WASM, RISC OS #{Release.riscos()} and Qt's sources...")
    rpcemu = Path.join(cache, Release.rpcemu_source_name())
    Fetch.fetch!(Release.rpcemu_url(), rpcemu, Release.rpcemu_sha256())
    rom_zip = Path.join(cache, Path.basename(Release.rom_zip_url()))
    Fetch.fetch!(Release.rom_zip_url(), rom_zip, Release.rom_zip_sha256())
    harddisc = Path.join(cache, Path.basename(Release.harddisc_url()))
    Fetch.fetch!(Release.harddisc_url(), harddisc, Release.harddisc_sha256())
    coi = fetch_coi!(cache)

    qt_sources =
      for {name, url, sha256} <- Release.qt_sources() do
        path = Path.join([cache, "qtsrc", name])
        Fetch.fetch!(url, path, sha256)
        path
      end

    IO.puts("  Toolchain: Emscripten #{Release.emsdk()}, Qt #{Release.qt()} for WebAssembly...")
    toolchain = toolchain!(Path.join(cache, "toolchain"))

    IO.puts("  Building RPCEmu-WASM with RISC OS #{Release.riscos()} and HardDisc4...")
    tree = source_tree!(cache, rpcemu, rom_zip)
    empty_dirs = hostfs!(tree, harddisc)
    enable_sound!(Path.join(tree, "rpc.cfg"))
    compile!(tree, toolchain)

    File.rm_rf!(game)
    File.mkdir_p!(game)
    for file <- @outputs, do: File.cp!(Path.join(tree, file), Path.join(game, file))
    File.cp!(coi, Path.join(game, "coi-serviceworker.js"))

    machine = %{version: Release.riscos(), empty_dirs: empty_dirs}
    File.write!(Path.join(game, "machine.json"), JSON.encode!(machine))
    File.write!(Path.join(game, "index.html"), page(machine))

    IO.puts("  Source...")
    publish_sources!(Path.join(game, "source"), [rpcemu | qt_sources])
    :ok
  end

  @doc "The page, with the folders the packer drops baked in."
  @spec page(map()) :: String.t()
  def page(machine), do: Page.render(:riscos, machine)

  @doc "rpc.cfg with the emulator's sound on (RPCEmu-WASM ships it off)."
  @spec sound_on(String.t()) :: String.t()
  def sound_on(cfg), do: Regex.replace(~r/^sound_enabled=\d/m, cfg, "sound_enabled=1")

  defp fetch_coi!(cache) do
    tgz = Path.join(cache, "coi-serviceworker-0.1.7.tgz")
    "sha512-" <> b64 = Release.coi_integrity()
    sha512 = b64 |> Base.decode64!() |> Base.encode16(case: :lower)

    unless File.regular?(tgz) and sha512_file(tgz) == sha512 do
      {_, 0} = System.cmd("curl", ["-fsSL", "-o", tgz, Release.coi_url()])
      actual = sha512_file(tgz)
      if actual != sha512, do: raise("coi-serviceworker: SHA-512 #{actual}, expected #{sha512}")
    end

    dir = Path.join(cache, "coi")
    File.rm_rf!(dir)
    File.mkdir_p!(dir)
    {_, 0} = System.cmd("tar", ["xzf", tgz, "-C", dir])
    Path.join([dir, "package", "coi-serviceworker.js"])
  end

  defp sha512_file(path),
    do: :crypto.hash(:sha512, File.read!(path)) |> Base.encode16(case: :lower)

  # emsdk at its release and Qt for WebAssembly beside the host Qt it needs.
  defp toolchain!(dir) do
    File.mkdir_p!(dir)
    emsdk = Path.join(dir, "emsdk")
    qt = Path.join(dir, "qt")
    qmake = Path.join([qt, Release.qt(), "wasm_multithread", "bin", "qmake"])

    unless File.dir?(emsdk) do
      sh!("git clone -q https://github.com/emscripten-core/emsdk.git #{emsdk}")
    end

    unless File.exists?(Path.join([emsdk, "upstream", "emscripten", "emcc"])) do
      sh!(
        "cd #{emsdk} && git fetch -q --tags && git checkout -q #{Release.emsdk()} && " <>
          "./emsdk install #{Release.emsdk()}"
      )
    end

    # Activation writes the toolchain's own paths: cheap, and right after a move.
    sh!("cd #{emsdk} && ./emsdk activate #{Release.emsdk()} > /dev/null")

    unless File.exists?(qmake) do
      venv = Path.join(dir, "aqt")
      host = if match?({:unix, :darwin}, :os.type()), do: "mac", else: "linux"

      sh!(
        "python3 -m venv #{venv} && #{venv}/bin/pip install -q aqtinstall==#{Release.aqtinstall()} && " <>
          "#{venv}/bin/aqt install-qt #{host} desktop #{Release.qt()} wasm_multithread " <>
          "-m qtmultimedia --autodesktop -O #{qt}"
      )
    end

    %{emsdk: emsdk, qmake: qmake}
  end

  defp source_tree!(cache, rpcemu, rom_zip) do
    build = Path.join(cache, "build")
    File.rm_rf!(build)
    File.mkdir_p!(build)
    {_, 0} = System.cmd("tar", ["xzf", rpcemu, "-C", build])
    [tree] = Path.wildcard(Path.join(build, "RPCEmu-*"))

    # RPCEmu reads every file in roms/ and joins them: the ROM is roms/riscos.
    {rom, 0} = System.cmd("unzip", ["-p", rom_zip, Release.rom_in_zip()])
    File.write!(Path.join([tree, "roms", "riscos"]), rom)
    tree
  end

  defp hostfs!(tree, harddisc) do
    hostfs = Path.join([tree, "wasm", "hostfs"])
    File.rm_rf!(hostfs)
    File.mkdir_p!(hostfs)

    excludes =
      Enum.flat_map(Release.excluded(), fn {path, _} -> ["--exclude", zip_path(path)] end)

    case System.cmd("python3", [
           "scripts/riscos_hostfs.py",
           harddisc,
           hostfs,
           "HardDisc4/" | excludes
         ]) do
      {json, 0} -> JSON.decode!(json)
      {out, code} -> raise "riscos_hostfs.py failed (#{code}): #{out}"
    end
  end

  # The zip names files without HostFS's ",ttt" type suffix.
  defp zip_path(path), do: Regex.replace(~r/,[0-9a-f]{3}$/, path, "")

  defp enable_sound!(cfg), do: File.write!(cfg, sound_on(File.read!(cfg)))

  defp compile!(tree, %{emsdk: emsdk, qmake: qmake}) do
    dir = Path.join([tree, "src", "qt6"])

    sh!(
      "source #{emsdk}/emsdk_env.sh > /dev/null && cd #{dir} && #{qmake} rpcemu.pro && " <>
        "make -j#{System.schedulers_online()}"
    )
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

  defp describe("RPCEmu-WASM-" <> _),
    do: "RPCEmu-WASM (commit #{Release.rpcemu_commit()}), the emulator as built"

  defp describe(name), do: "Qt #{Release.qt()} source (#{name}), linked into the emulator"

  defp sh!(command) do
    case System.cmd("bash", ["-c", command], stderr_to_stdout: true) do
      {_, 0} -> :ok
      {out, code} -> raise "#{command}\nfailed (#{code}):\n#{String.slice(out, -4000, 4000)}"
    end
  end

  defp check_prerequisites!(tools) do
    missing = Enum.reject(tools, &System.find_executable/1)
    if missing != [], do: raise("RISC OS build needs: #{Enum.join(missing, ", ")}")
  end
end
