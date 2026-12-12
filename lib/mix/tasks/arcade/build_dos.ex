defmodule Mix.Tasks.Arcade.BuildDos do
  @moduledoc """
  Builds the DOS PC — FreeDOS 1.4 on the v86 emulator — into
  `priv/static/arcade/freedos/`:

  1. download the FreeDOS packages, the DJGPP source archives and the classic
     programs from outside FreeDOS, each checked by SHA-256 (`Dos.Packages`,
     `Dos.Sources`, `Dos.Extras`), into `tmp/dos/` as a cache;
  2. lay every package on C: by the FreeDOS installer's rule (`Dos.Install`),
     each classic program in its own folder by its layout (`Dos.Extras`), and
     add our own boot files, banner and README (`priv/dos/`);
  3. assemble FreeDOS's boot code from its sources and write the hard disk
     image (`Dos.Image`);
  4. split it into zstd parts in a folder named by its hash (`Pc.Chunks`);
  5. put the v86 engine (`Pc.Engine`), our SeaBIOS build (`Pc.Seabios`) and
     the page beside it.

  `scripts/dos_boot_check.mjs` (`make test.dos.boot`) then boots the result.
  """

  alias Mix.Tasks.Arcade.Pc.{Chunks, Engine, Page, Seabios}

  alias Mix.Tasks.Arcade.Dos.{
    Extras,
    Fetch,
    Image,
    Install,
    Licenses,
    Menus,
    Packages,
    Shr,
    SourceIndex,
    Sources
  }

  @cache "tmp/dos"
  @priv "priv/dos"
  @chunk_size 262_144
  # DJGPP and Free Pascal run their own tools (cc1, as, ld) from their folders.
  @paths ~w(C:\\FDOS\\BIN C:\\FDOS\\LINKS C:\\DEVEL\\DJGPP\\BIN C:\\DEVEL\\FPC\\BIN\\GO32V2)
  # BLASTER names v86's Sound Blaster 16 (port 220h, IRQ 5, DMA 1 and 5): games
  # that find no BLASTER variable stay silent.
  @env %{
    "DJGPP" => "C:\\DEVEL\\DJGPP\\DJGPP.ENV",
    "EUDIR" => "C:\\DEVEL\\EUPHORIA",
    "BLASTER" => "A220 I5 D1 H5 T6"
  }

  # The languages whose packages bring no launcher: name typed at the prompt → program.
  @launchers [
    {"FBC", "DEVEL/FBC/FBC.EXE"},
    {"BWBASIC", "DEVEL/BWBASIC/BWBASIC.EXE"},
    {"BCC", "DEVEL/BCC/BIN/BCC.EXE"},
    {"FASM", "DEVEL/FASM/FASM.EXE"},
    # JWasmd (DPMI, HX) prints garbage under the resident CWSDPMI; the real-mode build does not.
    {"JWASM", "DEVEL/JWASM/JWASMR.EXE"},
    {"TINYASM", "DEVEL/TINYASM/TINYASM.EXE"},
    {"LUA", "DEVEL/LUA/BIN/LUA.EXE"},
    {"LUAC", "DEVEL/LUA/BIN/LUAC.EXE"},
    {"EX", "DEVEL/EUPHORIA/BIN/EX.EXE"},
    {"REXX", "DEVEL/REGINA/REXX.EXE"},
    {"SQLITE3", "DEVEL/SQLITE/SQLITE3.EXE"}
  ]

  # What the boot reads, in the order it reads it: written first, they sit
  # together at the start of the disk and lead their folders.
  @boot_files ~w(KERNEL.SYS FDCONFIG.SYS FDOS/BIN/COUNTRY.SYS FDOS/BIN/HIMEMX.EXE
                 FDOS/BIN/JEMM386.EXE FDOS/BIN/NANSI.SYS FDOS/BIN/COMMAND.COM COMMAND.COM
                 FDAUTO.BAT FDOS/BIN/FDAPM.COM FDOS/BIN/CTMOUSE.EXE RHC/BANNER.ANS)

  @spec build(String.t()) :: :ok
  def build(arcade_dir) do
    check_prerequisites!(~w(curl unzip nasm mformat mcopy docker))
    game = Path.join(arcade_dir, "freedos")

    IO.puts("  Fetching #{length(Packages.all())} FreeDOS packages...")
    packages = Enum.map(Packages.all(), &fetch_package!/1)

    IO.puts("  Fetching #{length(Sources.all())} DJGPP source archives...")
    Enum.each(Sources.all(), &fetch_source!/1)

    IO.puts("  Laying out C:...")

    launch =
      Image.nasm!(File.read!(Path.join(@priv, "LAUNCH.ASM")), "launch", Path.join(@cache, "boot"))

    plan = packages |> Enum.map(&extract!/1) |> Install.plan(launch)
    packaged = Map.new(plan, fn {dest, {_package, content}} -> {dest, content} end)

    IO.puts("  Fetching and laying out #{length(Extras.all())} classic programs...")

    files =
      Enum.reduce(Extras.all(), packaged, fn extra, acc ->
        {_id, laid} = lay_extra!(extra)
        merge_disjoint!(acc, laid)
      end)

    IO.puts("  Writing the disk image...")
    boot = Image.assemble_boot_code!(zip("kernel"), zip("fdisk"), Path.join(@cache, "boot"))
    image = Path.join(@cache, "hda.img")

    drive =
      files
      |> Menus.drop_defaults()
      |> Map.merge(our_files(files, launch))
      |> Map.merge(Menus.files(programs()))

    check_launchers!(drive, launch)

    Image.build!(drive, boot, image,
      boot_files: @boot_files,
      first: ~w(FDOS RHC)
    )

    File.rm_rf!(game)
    dir = Chunks.dir_name(Fetch.sha256_file(image))
    %{size: size, parts: parts} = Chunks.split!(image, Path.join(game, dir), @chunk_size)
    IO.puts("  #{parts} parts of #{div(@chunk_size, 1024)} KiB in #{dir}/")

    disk = %{url: "#{dir}/hda.img.zst", size: size, chunk_size: @chunk_size}
    File.write!(Path.join(game, "disk.json"), JSON.encode!(disk))

    IO.puts("  Engine, BIOS and page...")
    Engine.install!(Path.join(@cache, "cache"), game)
    seabios = Path.join(@cache, "seabios")
    Seabios.build!(seabios)

    for bin <- ~w(seabios.bin vgabios.bin),
        do: File.cp!(Path.join(seabios, bin), Path.join(game, bin))

    File.write!(Path.join(game, "index.html"), page(disk))

    IO.puts("  Licences and source...")
    extract_dir = Path.join(@cache, "extract")

    packages_text =
      Licenses.generate!(
        Packages.all(),
        extract_dir,
        Path.join(@cache, "packages"),
        &source_files/1
      )

    extras_text = Licenses.extras_text(Extras.all(), drive, &extra_source_files/1)
    File.write!(Path.join(@cache, "freedos_packages.txt"), packages_text <> "\n" <> extras_text)
    publish_sources!(Path.join(game, "source"), seabios)
    :ok
  end

  @doc "The source archives published for a package: its own zip, or DJGPP's."
  @spec source_files(map()) :: [String.t()]
  def source_files(%{id: id, source: :own}), do: [id <> ".zip"]
  def source_files(%{source: {:external, ids}}), do: Enum.map(ids, &(&1 <> ".zip"))

  defp publish_sources!(dir, seabios) do
    File.mkdir_p!(dir)

    own =
      for %{source: :own} = p <- Packages.all() do
        {zip(p.id), "FreeDOS 1.4 package #{p.id} #{p.version} (its SOURCE/ tree inside)"}
      end

    djgpp =
      for s <- Sources.all() do
        users = for %{source: {:external, ids}} = p <- Packages.all(), s.id in ids, do: p.id

        {Path.join([@cache, "sources", s.id <> ".zip"]),
         "DJGPP's source archive, for #{Enum.join(users, ", ")}"}
      end

    bios = [
      {Path.join(seabios, "seabios-#{Seabios.release()}.tar.gz"),
       "SeaBIOS #{Seabios.release()} (commit #{Seabios.commit()}), as built"},
      {Path.join(seabios, "seabios.config"), "v86's SeaBIOS configuration, as built"}
    ]

    extras =
      for extra <- Extras.all(), {path, what} <- extra_sources!(extra), do: {path, what}

    entries =
      for {path, what} <- own ++ djgpp ++ extras ++ bios do
        File.cp!(path, Path.join(dir, Path.basename(path)))
        %{file: Path.basename(path), what: what, sha256: Fetch.sha256_file(path)}
      end

    File.write!(Path.join(dir, "index.html"), SourceIndex.html(entries))
  end

  @doc "The page, with the disk's address, size and part size baked in."
  @spec page(map()) :: String.t()
  def page(disk), do: Page.render(:dos, %{disk: disk})

  # The games: each gets a command with its name (C:\\FDOS\\LINKS\\<ID>.BAT) that
  # enters its folder, runs it and comes back, and a line in GAMES. Where the
  # package brings a launcher of the same name, ours takes its place.
  @games [
    %{id: "blkdrop", dir: "BLKDROP", exe: "BLKDROP.EXE", title: "BlockDrop"},
    %{id: "eliza", dir: "ELIZA", exe: "ELIZA.EXE", title: "Eliza"},
    %{id: "empong", dir: "EMPONG", exe: "EMPONG.EXE", title: "Emeritus Pong"},
    %{id: "fmines", dir: "FMINES", exe: "FMINES.EXE", title: "FancyMines"},
    %{id: "gnuchess", dir: "GNUCHESS", exe: "GNUCHESS.EXE", title: "GNU Chess"},
    %{id: "hangman", dir: "HANGMAN", exe: "HANGMAN.EXE", title: "Hangman"},
    %{id: "ivan", dir: "IVAN", exe: "IVAN.EXE", title: "Iter Vehemens ad Necem (IVAN)"},
    %{id: "lincrawl", dir: "LINCRAWL", exe: "CRAWL.EXE", title: "Linley's Dungeon Crawl"},
    %{id: "liquiwar", dir: "LIQUIWAR", exe: "LWDOS.EXE", title: "Liquid War"},
    %{
      id: "mistral",
      dir: "MISTRAL",
      exe: "GAME.EXE",
      title: "The Mistral Report: Invisible Affairs"
    },
    %{id: "nethack", dir: "NETHACK", exe: "NETHACK.EXE", title: "NetHack"},
    %{id: "nge_nibb", dir: "NGE_NIBB", exe: "NIBBLES.EXE", title: "NGE Nibbles"},
    %{id: "noudar", dir: "NOUDAR", exe: "NOUDAR.EXE", title: "Dungeons of Noudar 3D"},
    %{id: "qtetris", dir: "QTETRIS", exe: "QTETRIS.EXE", title: "TETRIS Queen"},
    %{id: "row4", dir: "ROW4", exe: "ROW4T.COM", title: "Four in a row"},
    %{id: "sayswho", dir: "SAYSWHO", exe: "SAYSWHO.EXE", title: "SaysWho"},
    %{id: "senet", dir: "SENET", exe: "SENET.EXE", title: "Senet"},
    %{id: "smiley", dir: "SMILEY", exe: "SMILEY.EXE", title: "Smiley"},
    %{id: "sudoku86", dir: "SUDOKU86", exe: "SUDOKU86.EXE", title: "Sudoku86"},
    %{id: "vitetris", dir: "VITETRIS", exe: "TETRIS.EXE", title: "Vitetris"},
    %{id: "zmiy", dir: "ZMIY", exe: "ZMIY.EXE", title: "Zmiy"}
  ]

  @doc "The games on C:: id (the command), folder under C:\\GAMES, program, title."
  @spec games() :: [%{id: String.t(), dir: String.t(), exe: String.t(), title: String.t()}]
  def games, do: @games

  @doc "Launchers written for the languages that bring none: `{name, program on C:}`."
  @spec launchers() :: [{String.t(), String.t()}]
  def launchers, do: @launchers

  @doc """
  Our files on C:: the boot files, a copy of the kernel and shell at the root,
  the languages' launchers (`launch` is the assembled launcher code), DOS/4GW
  on the PATH, banner and README. Raises when a launcher's program is not on
  the drive.
  """
  @spec our_files(map(), binary()) :: map()
  def our_files(files, launch) do
    by_upper = Map.new(files, fn {path, content} -> {String.upcase(path), content} end)

    launchers =
      for {name, target} <- @launchers, into: %{} do
        unless Map.has_key?(by_upper, target),
          do: raise("launcher #{name}: #{target} is not on the drive")

        {"FDOS/LINKS/#{name}.COM", Install.launcher(launch, target)}
      end

    ours =
      for file <- File.ls!(Path.join(@priv, "LINKS")), into: %{} do
        {"FDOS/LINKS/" <> file,
         @priv |> Path.join("LINKS/" <> file) |> File.read!() |> Image.dos_lines()}
      end

    game_launchers =
      for %{id: id, dir: dir, exe: exe} <- @games, into: %{} do
        unless Map.has_key?(by_upper, "GAMES/#{dir}/#{exe}"),
          do: raise("game #{id}: GAMES/#{dir}/#{exe} is not on the drive")

        script =
          "@ECHO OFF\nC:\nCD \\GAMES\\#{dir}\n#{Path.rootname(exe)} %1 %2 %3 %4 %5 %6 %7 %8 %9\nCD \\\n"

        {"FDOS/LINKS/#{String.upcase(id)}.BAT", Image.dos_lines(script)}
      end

    extra_launchers =
      for extra <- Extras.all(), command <- extra.commands, into: %{} do
        {path, text} = Extras.launcher(command)
        {path, Image.dos_lines(text)}
      end

    launchers
    |> Map.merge(game_launchers)
    |> merge_disjoint!(extra_launchers)
    |> Map.merge(ours)
    |> Map.put("RHC/GAMES.TXT", games_list())
    |> Map.merge(%{
      "FDOS/BIN/DOS4GW.EXE" => Map.fetch!(by_upper, "DEVEL/BWBASIC/DOS4GW.EXE"),
      "KERNEL.SYS" => Map.fetch!(files, "FDOS/BIN/KERNL386.SYS"),
      "COMMAND.COM" => Map.fetch!(files, "FDOS/BIN/COMMAND.COM"),
      "FDCONFIG.SYS" => Image.fdconfig(),
      "FDAUTO.BAT" => Image.fdauto(@paths, @env),
      "README.TXT" => @priv |> Path.join("README.TXT") |> File.read!() |> Image.dos_lines(),
      "RHC/BANNER.ANS" => {:file, Path.join(@priv, "RHC/BANNER.ANS")},
      "TEMP/README.TXT" => Image.dos_lines("Temporary files.\n")
    })
  end

  @doc "The catalogue's programs (`priv/dos/programs.json`), as the menus read them."
  @spec programs() :: [map()]
  def programs do
    @priv
    |> Path.join("programs.json")
    |> File.read!()
    |> JSON.decode!()
    |> Map.fetch!("programs")
    |> Enum.map(&atomize/1)
  end

  defp atomize(%{} = map), do: Map.new(map, fn {k, v} -> {String.to_atom(k), atomize(v)} end)
  defp atomize(list) when is_list(list), do: Enum.map(list, &atomize/1)
  defp atomize(value), do: value

  @doc "Raise unless every `.COM` launcher on the drive points at a file that is on it."
  @spec check_launchers!(map(), binary()) :: :ok
  def check_launchers!(files, launch) do
    on_drive = MapSet.new(Map.keys(files), &String.upcase/1)

    broken =
      for {"FDOS/LINKS/" <> name = path, content} <- files,
          String.ends_with?(String.upcase(name), ".COM"),
          is_binary(content),
          String.starts_with?(content, launch),
          "C:\\" <> program =
            content
            |> binary_part(byte_size(launch), byte_size(content) - byte_size(launch))
            |> String.trim_trailing(<<0>>),
          not MapSet.member?(on_drive, String.replace(program, "\\", "/")),
          do: "#{path} → C:\\#{program}"

    if broken == [],
      do: :ok,
      else: raise("launchers point at missing files: #{Enum.join(broken, ", ")}")
  end

  defp games_list do
    ours = for %{id: id, title: title} <- @games, do: {String.upcase(id), title}

    classics =
      for extra <- Extras.all(),
          %{dir: "GAMES/" <> _} = command <- extra.commands,
          do: {command.name, command.title}

    rows =
      for {name, title} <- Enum.sort(ours ++ classics),
          do: "  " <> String.pad_trailing(name, 10) <> title

    Image.dos_lines(
      Enum.join(
        ["The games on this PC. Type a game's command to play it."] ++
          ["Most games quit with Esc; read each game's own help for its keys.", ""] ++
          rows,
        "\n"
      ) <> "\n"
    )
  end

  defp fetch_package!(package) do
    path = zip(package.id)
    Fetch.fetch!(Packages.url(package), path, package.sha256)

    case {package.source, Fetch.has_source?(path)} do
      {:own, false} -> raise "#{package.id}: listed with its own source, but its zip has none"
      _ -> {package.id, path}
    end
  end

  defp fetch_source!(source) do
    Fetch.fetch!(source.url, Path.join([@cache, "sources", source.id <> ".zip"]), source.sha256)
  end

  defp extract!({id, zip_path}) do
    dest = Path.join([@cache, "extract", id])
    File.rm_rf!(dest)
    files = Fetch.extract!(zip_path, dest)
    {id, for(f <- files, do: {f, {:file, Path.join(dest, f)}})}
  end

  defp zip(id), do: Path.join([@cache, "packages", id <> ".zip"])

  @doc "Merge two sets of files on C:; a path both write (FAT ignores case) fails the build."
  @spec merge_disjoint!(map(), map()) :: map()
  def merge_disjoint!(files, more) do
    taken = MapSet.new(Map.keys(files), &String.upcase/1)

    case Enum.filter(Map.keys(more), &MapSet.member?(taken, String.upcase(&1))) do
      [] -> Map.merge(files, more)
      clashes -> raise "written twice on C:: #{Enum.join(Enum.sort(clashes), ", ")}"
    end
  end

  # One classic program: its downloads fetched and checked, then laid on C:.
  defp lay_extra!(extra) do
    dir = Path.join([@cache, "extras", extra.id])

    files =
      for download <- extra.downloads, reduce: %{} do
        acc ->
          path = Path.join(dir, download.file)
          Fetch.fetch!(download.url, path, download.sha256)
          merge_disjoint!(acc, unpack_extra!(extra, download, path))
      end

    if files == %{}, do: raise("#{extra.id}: nothing lands on C:")
    {extra.id, files}
  end

  defp unpack_extra!(_extra, %{unpack: :none}, _path), do: %{}
  defp unpack_extra!(_extra, %{unpack: {:file, dest}}, path), do: %{dest => {:file, path}}

  # An installer that is itself an archive holding the real one (UCBLogo's
  # self-extractor carries INSTALLU.EXE): the inner archive is laid out.
  defp unpack_extra!(extra, %{unpack: {:nested_zip, member, layout}} = download, path) do
    outer = Path.join([@cache, "extract-extras", extra.id, "outer"])
    File.rm_rf!(outer)
    names = Fetch.extract_all!(path, outer)
    unless member in names, do: raise("#{extra.id}: #{member} is not in #{download.file}")
    unpack_extra!(extra, %{download | unpack: {:zip, layout}}, Path.join(outer, member))
  end

  # An Apogee shareware installer: the files its .SHR archive holds (what
  # INSTALL.EXE writes, the version VENDOR.DOC names for distribution).
  defp unpack_extra!(extra, %{unpack: {:shr, member, layout}} = download, path) do
    {:ok, entries} = :zip.unzip(String.to_charlist(path), [:memory])

    shr =
      Enum.find_value(entries, fn {name, bytes} ->
        if String.upcase(List.to_string(name)) == String.upcase(member), do: bytes
      end) || raise("#{extra.id}: #{member} is not in #{download.file}")

    dest_dir = Path.join([@cache, "extract-extras", extra.id, Path.rootname(member)])
    File.rm_rf!(dest_dir)
    File.mkdir_p!(dest_dir)

    for {name, data} <- Shr.files(shr), reduce: %{} do
      acc ->
        file = Path.join(dest_dir, name)
        File.write!(file, data)
        {:copy, dest} = Extras.place(name, layout, extra.exclude)
        merge_disjoint!(acc, %{dest => {:file, file}})
    end
  end

  defp unpack_extra!(extra, %{unpack: {:zip, layout}}, path) do
    dest_dir = Path.join([@cache, "extract-extras", extra.id, Path.rootname(Path.basename(path))])
    File.rm_rf!(dest_dir)
    names = Fetch.extract_all!(path, dest_dir)

    for name <- names,
        {:copy, dest} <- [Extras.place(name, layout, extra.exclude)],
        reduce: %{} do
      acc -> merge_disjoint!(acc, %{dest => {:file, Path.join(dest_dir, name)}})
    end
  end

  @doc "The file names published beside the PC as a classic program's source."
  @spec extra_source_files(map()) :: [String.t()]
  def extra_source_files(extra) do
    for source <- extra.sources do
      case source do
        {:download, file} -> file
        {:zip_tree, file, _prefix} -> "#{extra.id}-source-#{Path.rootname(file)}.zip"
      end
    end
  end

  # Each published source archive of a classic program, with what it is.
  defp extra_sources!(extra) do
    dir = Path.join([@cache, "extras", extra.id])

    for {source, name} <- Enum.zip(extra.sources, extra_source_files(extra)) do
      case source do
        {:download, file} ->
          {Path.join(dir, file), "#{extra.title}: the source, as published by its authors"}

        {:zip_tree, file, prefix} ->
          out = Path.join(dir, name)
          Fetch.repack_tree!(Path.join(dir, file), prefix, extra.exclude, out)

          {out,
           "#{extra.title}: the source tree of its official archive (#{file}), " <>
             "without files that are not the authors' to license"}
      end
    end
  end

  defp check_prerequisites!(commands) do
    missing = Enum.reject(commands, &System.find_executable/1)
    if missing != [], do: raise("Missing tools for the DOS build: #{Enum.join(missing, ", ")}")
  end
end
