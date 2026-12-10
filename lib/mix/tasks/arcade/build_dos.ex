defmodule Mix.Tasks.Arcade.BuildDos do
  @moduledoc """
  Builds the DOS PC — FreeDOS 1.4 on the v86 emulator — into
  `priv/static/arcade/freedos/`:

  1. download the FreeDOS packages and the DJGPP source archives, each checked
     by SHA-256 (`Dos.Packages`, `Dos.Sources`), into `tmp/dos/` as a cache;
  2. lay every package on C: by the FreeDOS installer's rule (`Dos.Install`)
     and add our own boot files, banner and README (`priv/dos/`);
  3. assemble FreeDOS's boot code from its sources and write the hard disk
     image (`Dos.Image`);
  4. split it into zstd parts in a folder named by its hash (`Dos.Chunks`);
  5. put the v86 engine (`Dos.Engine`), our SeaBIOS build (`Dos.Seabios`) and
     the page beside it.

  `scripts/dos_boot_check.mjs` (`make test.dos.boot`) then boots the result.
  """

  alias Mix.Tasks.Arcade.Dos.{Chunks, Engine, Fetch, Image, Install, Packages, Seabios, Sources}

  @cache "tmp/dos"
  @priv "priv/dos"
  @chunk_size 262_144
  @paths ~w(C:\\FDOS\\BIN C:\\FDOS\\LINKS)

  # What the boot reads, in the order it reads it: written first, they sit
  # together at the start of the disk and lead their folders.
  @boot_files ~w(KERNEL.SYS FDCONFIG.SYS FDOS/BIN/COUNTRY.SYS FDOS/BIN/HIMEMX.EXE
                 FDOS/BIN/JEMM386.EXE FDOS/BIN/NANSI.SYS FDOS/BIN/COMMAND.COM COMMAND.COM
                 FDAUTO.BAT FDOS/BIN/FDAPM.COM FDOS/BIN/CTMOUSE.EXE RHC/BANNER.ANS)

  @spec build(String.t()) :: :ok
  def build(arcade_dir) do
    check_prerequisites!(~w(curl nasm mformat mcopy docker))
    game = Path.join(arcade_dir, "freedos")

    IO.puts("  Fetching #{length(Packages.all())} FreeDOS packages...")
    packages = Enum.map(Packages.all(), &fetch_package!/1)

    IO.puts("  Fetching #{length(Sources.all())} DJGPP source archives...")
    Enum.each(Sources.all(), &fetch_source!/1)

    IO.puts("  Laying out C:...")
    plan = packages |> Enum.map(&extract!/1) |> Install.plan()
    files = Map.new(plan, fn {dest, {_package, content}} -> {dest, content} end)

    IO.puts("  Writing the disk image...")
    boot = Image.assemble_boot_code!(zip("kernel"), zip("fdisk"), Path.join(@cache, "boot"))
    image = Path.join(@cache, "hda.img")

    Image.build!(Map.merge(files, our_files(files)), boot, image,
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
    :ok
  end

  @doc "The page, with the disk's address, size and part size baked in."
  @spec page(map()) :: String.t()
  def page(disk) do
    @priv
    |> Path.join("index.html.eex")
    |> EEx.eval_file(assigns: [disk_json: JSON.encode!(disk)])
  end

  @doc "Our files on C:: the boot files, a copy of the kernel and shell at the root, banner, README."
  @spec our_files(map()) :: map()
  def our_files(files) do
    %{
      "KERNEL.SYS" => Map.fetch!(files, "FDOS/BIN/KERNL386.SYS"),
      "COMMAND.COM" => Map.fetch!(files, "FDOS/BIN/COMMAND.COM"),
      "FDCONFIG.SYS" => Image.fdconfig(),
      "FDAUTO.BAT" => Image.fdauto(@paths, %{}),
      "README.TXT" => @priv |> Path.join("README.TXT") |> File.read!() |> Image.dos_lines(),
      "RHC/BANNER.ANS" => {:file, Path.join(@priv, "RHC/BANNER.ANS")},
      "TEMP/README.TXT" => Image.dos_lines("Temporary files.\n")
    }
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

  defp check_prerequisites!(commands) do
    missing = Enum.reject(commands, &System.find_executable/1)
    if missing != [], do: raise("Missing tools for the DOS build: #{Enum.join(missing, ", ")}")
  end
end
