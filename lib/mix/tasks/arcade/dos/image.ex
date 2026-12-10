defmodule Mix.Tasks.Arcade.Dos.Image do
  @moduledoc """
  The hard disk image the DOS PC boots: a master boot record, one active
  FAT32 LBA partition, FreeDOS's own boot sector on it, and the drive's files.

  The boot code is FreeDOS's, assembled here from its sources: the MBR from
  FDISK's `BOOTNORM.ASM`, the partition's boot sector from the kernel's
  `boot32lb.asm`. The partition is formatted by mtools; then the boot sector is
  written the way FreeDOS `SYS` writes it — FreeDOS's code around the BPB the
  format chose, OEM `FRDOS5.1`, booting from the first hard disk — so no DOS
  has to run to make the drive bootable.

  The pure parts (records, boot files) are separate from `build!/2`, which
  drives nasm and mtools.
  """

  @sector 512
  @bpb_from 0x0B
  @bpb_to 0x5A
  @backup_boot 0x32
  @reserved_sectors 0x0E
  @drive_number 0x40
  @first_hard_disk 0x80
  @fat32_lba 0x0C

  @priv "priv/dos"

  @doc "The MBR: `code`'s boot code with one active partition of `type` (FAT32 LBA by default) and the signature."
  @spec mbr(binary(), non_neg_integer(), pos_integer(), byte()) :: binary()
  def mbr(code, start_lba, sectors, type \\ @fat32_lba)

  def mbr(code, start_lba, sectors, type) when byte_size(code) == @sector do
    entry =
      <<@first_hard_disk, 0xFE, 0xFF, 0xFF, type, 0xFE, 0xFF, 0xFF, start_lba::little-32,
        sectors::little-32>>

    binary_part(code, 0, 446) <> entry <> :binary.copy(<<0>>, 48) <> <<0x55, 0xAA>>
  end

  def mbr(_code, _start, _sectors, _type),
    do: raise(ArgumentError, "MBR code must be one sector")

  @doc """
  The partition's boot sector as FreeDOS `SYS` writes it on FAT32: FreeDOS's
  `code`, the BPB of the `formatted` sector, OEM `FRDOS5.1`, drive 0x80, and the
  backup boot sector at 6 when the format's is not valid.
  """
  @spec boot_sector(binary(), binary()) :: binary()
  def boot_sector(code, formatted)
      when byte_size(code) == @sector and byte_size(formatted) == @sector do
    bpb = binary_part(formatted, @bpb_from, @bpb_to - @bpb_from)

    sector =
      binary_part(code, 0, 3) <>
        "FRDOS5.1" <> bpb <> binary_part(code, @bpb_to, @sector - @bpb_to)

    sector
    |> put_byte(@drive_number, @first_hard_disk)
    |> fix_backup_boot()
  end

  @doc "`FDCONFIG.SYS`, in DOS line endings."
  @spec fdconfig() :: binary()
  def fdconfig, do: @priv |> Path.join("FDCONFIG.SYS") |> File.read!() |> dos_lines()

  @doc "`FDAUTO.BAT` for a `PATH` and extra environment variables, in DOS line endings."
  @spec fdauto([String.t()], %{String.t() => String.t()}) :: binary()
  def fdauto(paths, env) do
    @priv
    |> Path.join("FDAUTO.BAT.eex")
    |> EEx.eval_file(assigns: [paths: paths, env: Enum.sort(env)])
    |> dos_lines()
  end

  @doc "Text with every line ending as `\\r\\n`."
  @spec dos_lines(binary()) :: binary()
  def dos_lines(text), do: text |> String.replace("\r\n", "\n") |> String.replace("\n", "\r\n")

  @start_lba 2048
  # 2026-12-10 00:00 UTC: the date of every file and folder this build writes itself.
  @fixed_mtime 1_796_860_800
  @fat16 0x06

  @doc """
  Assemble FreeDOS's boot code with nasm from the sources inside the kernel
  and FDISK package zips: `%{mbr: BOOTNORM.ASM, vbr: boot32lb.asm}`.
  """
  @spec assemble_boot_code!(String.t(), String.t(), String.t()) :: %{mbr: binary(), vbr: binary()}
  def assemble_boot_code!(kernel_zip, fdisk_zip, work_dir) do
    File.mkdir_p!(work_dir)
    kernel = inner_file!(kernel_zip, "SOURCE/KERNEL/SOURCES.ZIP", "boot/boot32lb.asm")
    fdisk = inner_file!(fdisk_zip, "SOURCE/FDISK/SOURCES.ZIP", "BOOTNORM.ASM")
    %{mbr: nasm!(fdisk, "mbr", work_dir), vbr: nasm!(kernel, "vbr", work_dir)}
  end

  @doc """
  Write a hard disk image: the MBR, one partition of `size_mib` MiB at sector
  2048 formatted by mtools, and every file of `files` (`%{path on the drive =>
  binary | {:file, path}}`), names in upper case so DOS sees them as written.

  `fat: 32` (the default) is the bootable C: — FAT32 LBA with FreeDOS's boot
  sector (`boot.vbr`); `fat: 16` is a plain data disk, as the test disk is.
  `boot_files:` lists the files the boot reads (paths on the drive, any case):
  they are written before anything else, so they sit together at the start of
  the disk and lead their folders, and the browser fetches few parts to boot.
  `first:` names the folders to write next, right after the root's files (see
  `copy_order/3`).
  """
  @spec build!(%{String.t() => binary() | {:file, String.t()}}, map(), String.t(), keyword()) ::
          :ok
  def build!(files, boot, image, opts \\ []) do
    fat = Keyword.get(opts, :fat, 32)
    sectors = Keyword.get(opts, :size_mib, 512) * 2048
    offset = @start_lba * @sector
    target = "#{image}@@#{offset}"

    File.rm(image)
    {:ok, io} = File.open(image, [:write, :binary])
    :ok = :file.pwrite(io, (@start_lba + sectors) * @sector - 1, <<0>>)
    File.close(io)

    format_args =
      ["-i", target, "-T", "#{sectors}", "-H", "#{@start_lba}", "-h", "255", "-s", "63"] ++
        if(fat == 32, do: ["-F", "-c", "8"], else: []) ++
        ["-v", "FREEDOS", "-N", "52484332", "::"]

    mtools!("mformat", format_args)

    if fat == 32 do
      vbr = boot_sector(boot.vbr, pread!(image, offset, @sector))
      <<backup::little-16>> = binary_part(vbr, @backup_boot, 2)
      pwrite!(image, offset, vbr)
      pwrite!(image, offset + backup * @sector, vbr)
    end

    pwrite!(
      image,
      0,
      mbr(boot.mbr, @start_lba, sectors, if(fat == 32, do: @fat32_lba, else: @fat16))
    )

    copy_files!(files, target, image <> ".staging", opts)
  end

  @doc """
  The order of the root's entries when writing the drive: its files first, then
  the `first` folders in that order, then the other folders alphabetically.
  The browser fetches the disk in parts, so the boot is faster when the files it
  reads are written one after the other at the start.
  """
  @spec copy_order([String.t()], (String.t() -> boolean()), [String.t()]) :: [String.t()]
  def copy_order(entries, dir?, first) do
    {dirs, files} = Enum.split_with(entries, dir?)
    leading = Enum.filter(first, &(&1 in dirs))
    Enum.sort(files) ++ leading ++ Enum.sort(dirs -- leading)
  end

  defp copy_files!(files, target, staging, opts) do
    File.rm_rf!(staging)

    # Same inputs, same image: a package file keeps its own date, ours and every
    # folder get a fixed one, and mcopy -m carries the dates onto the drive.
    for {dest, content} <- files do
      path = Path.join(staging, String.upcase(dest))
      File.mkdir_p!(Path.dirname(path))

      case content do
        {:file, source} ->
          File.cp!(source, path)
          File.touch!(path, File.stat!(source, time: :posix).mtime)

        bytes ->
          File.write!(path, bytes)
          File.touch!(path, @fixed_mtime)
      end
    end

    for dir <- Path.wildcard(Path.join(staging, "**")),
        File.dir?(dir),
        do: File.touch!(dir, @fixed_mtime)

    # The boot's files go first, on an empty drive (each folder made once), and
    # leave the staging tree, so the copy of the rest merges without clashes.
    Enum.reduce(Keyword.get(opts, :boot_files, []), MapSet.new(), fn path, made ->
      dest = String.upcase(path)
      parents = dest |> Path.dirname() |> Path.split() |> Enum.reject(&(&1 == "."))
      dirs = for depth <- 1..length(parents)//1, do: Enum.join(Enum.take(parents, depth), "/")

      made =
        Enum.reduce(dirs, made, fn dir, made ->
          if dir in made do
            made
          else
            mtools!("mmd", ["-i", target, "::/" <> dir])
            MapSet.put(made, dir)
          end
        end)

      staged = Path.join(staging, dest)
      mtools!("mcopy", ["-m", "-Q", "-i", target, staged, "::/" <> dest])
      File.rm!(staged)
      made
    end)

    first = Keyword.get(opts, :first, [])
    order = copy_order(File.ls!(staging), &File.dir?(Path.join(staging, &1)), first)

    for entry <- order do
      mtools!("mcopy", ["-s", "-m", "-Q", "-i", target, Path.join(staging, entry), "::/"])
    end

    File.rm_rf!(staging)
    :ok
  end

  defp inner_file!(zip, inner_zip, file) do
    {:ok, [{_, inner}]} =
      :zip.extract(String.to_charlist(zip), [:memory, file_list: [String.to_charlist(inner_zip)]])

    {:ok, [{_, bytes}]} = :zip.extract(inner, [:memory, file_list: [String.to_charlist(file)]])
    bytes
  end

  @doc "Assemble `source` with nasm into a flat binary (`work_dir` holds the files)."
  @spec nasm!(binary(), String.t(), String.t()) :: binary()
  def nasm!(source, name, work_dir) do
    File.mkdir_p!(work_dir)
    asm = Path.join(work_dir, name <> ".asm")
    bin = Path.join(work_dir, name <> ".bin")
    File.write!(asm, source)

    case System.cmd("nasm", ["-f", "bin", "-o", bin, asm], stderr_to_stdout: true) do
      {_, 0} -> File.read!(bin)
      {out, code} -> raise "nasm failed on #{name} (exit #{code}):\n#{out}"
    end
  end

  defp mtools!(command, args) do
    env = [{"MTOOLS_SKIP_CHECK", "1"}, {"SOURCE_DATE_EPOCH", "#{@fixed_mtime}"}]

    case System.cmd(command, args, stderr_to_stdout: true, env: env) do
      {_, 0} -> :ok
      {out, code} -> raise "#{command} failed (exit #{code}): #{Enum.join(args, " ")}\n#{out}"
    end
  end

  defp pread!(path, offset, length) do
    {:ok, io} = File.open(path, [:read, :binary])
    {:ok, bytes} = :file.pread(io, offset, length)
    File.close(io)
    bytes
  end

  defp pwrite!(path, offset, bytes) do
    {:ok, io} = File.open(path, [:read, :write, :binary])
    :ok = :file.pwrite(io, offset, bytes)
    File.close(io)
  end

  defp fix_backup_boot(sector) do
    <<backup::little-16>> = binary_part(sector, @backup_boot, 2)
    <<reserved::little-16>> = binary_part(sector, @reserved_sectors, 2)

    if backup < 1 or backup > reserved, do: put_word(sector, @backup_boot, 6), else: sector
  end

  defp put_byte(bin, offset, byte) do
    <<head::binary-size(^offset), _::8, tail::binary>> = bin
    <<head::binary, byte, tail::binary>>
  end

  defp put_word(bin, offset, word) do
    <<head::binary-size(^offset), _::16, tail::binary>> = bin
    <<head::binary, word::little-16, tail::binary>>
  end
end
