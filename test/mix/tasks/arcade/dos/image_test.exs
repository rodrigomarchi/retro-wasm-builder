defmodule Mix.Tasks.Arcade.Dos.ImageTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.Image

  # 446 bytes of boot code followed by an empty table and the signature, as
  # nasm writes BOOTNORM.ASM.
  @mbr_code :binary.copy(<<0xFA>>, 446) <> :binary.copy(<<0>>, 64) <> <<0x55, 0xAA>>

  describe "the master boot record" do
    test "keeps the boot code and holds one active FAT32 LBA partition" do
      mbr = Image.mbr(@mbr_code, 2048, 1_048_576)

      assert byte_size(mbr) == 512
      assert binary_part(mbr, 0, 446) == binary_part(@mbr_code, 0, 446)

      <<status, _chs_start::binary-3, type, _chs_end::binary-3, start::little-32,
        sectors::little-32>> = binary_part(mbr, 446, 16)

      assert {status, type, start, sectors} == {0x80, 0x0C, 2048, 1_048_576}
      assert binary_part(mbr, 462, 48) == :binary.copy(<<0>>, 48)
      assert binary_part(mbr, 510, 2) == <<0x55, 0xAA>>
    end

    test "refuses boot code that is not one sector" do
      assert_raise ArgumentError, fn -> Image.mbr(<<0>>, 2048, 100) end
    end
  end

  describe "the partition's boot sector, as FreeDOS SYS writes it" do
    setup do
      code = <<0xEB, 0x58, 0x90>> <> :binary.copy(<<0xC0>>, 507) <> <<0x55, 0xAA>>

      # What mformat wrote: its own code around the BPB we must keep.
      bpb = for(i <- 0x0B..0x59, into: <<>>, do: <<rem(i, 251)>>)
      formatted = <<0xEB, 0x3C, 0x90, "MTOO4050">> <> bpb <> :binary.copy(<<0x11>>, 422)

      %{code: code, formatted: formatted, bpb: bpb}
    end

    test "is FreeDOS's code with the disk's own BPB", %{code: c, formatted: f, bpb: bpb} do
      sector = Image.boot_sector(c, f)

      assert byte_size(sector) == 512
      assert binary_part(sector, 0, 3) == binary_part(c, 0, 3)
      # The whole BPB but the two fields SYS sets: backup sector (0x32) and drive (0x40).
      for {from, to} <- [{0x0B, 0x32}, {0x34, 0x40}, {0x41, 0x5A}] do
        assert binary_part(sector, from, to - from) == binary_part(bpb, from - 0x0B, to - from)
      end

      assert binary_part(sector, 0x5A, 512 - 0x5A) == binary_part(c, 0x5A, 512 - 0x5A)
    end

    test "names FreeDOS as the OEM and boots from the first hard disk", %{code: c, formatted: f} do
      sector = Image.boot_sector(c, f)

      assert binary_part(sector, 3, 8) == "FRDOS5.1"
      assert :binary.at(sector, 0x40) == 0x80
    end

    test "points the backup boot sector at sector 6 when the disk's is not valid", %{code: c} do
      bpb = :binary.copy(<<0>>, 0x5A - 0x0B)
      formatted = <<0xEB, 0x3C, 0x90, "MTOO4050">> <> bpb <> :binary.copy(<<0>>, 422)

      sector = Image.boot_sector(c, formatted)

      assert binary_part(sector, 0x32, 2) == <<6::little-16>>
    end
  end

  describe "the order files are written in" do
    test "the root's files, then the folders the boot reads, then the rest alphabetically" do
      entries = ~w(APPS DEVEL FDAUTO.BAT FDOS GAMES KERNEL.SYS RHC)
      dirs = ~w(APPS DEVEL FDOS GAMES RHC)

      assert Image.copy_order(entries, &(&1 in dirs), ~w(FDOS RHC)) ==
               ~w(FDAUTO.BAT KERNEL.SYS FDOS RHC APPS DEVEL GAMES)
    end
  end

  describe "writing an image" do
    @describetag :tmp_dir

    test "the boot's files are written first, so they lead their folder", %{tmp_dir: dir} do
      files =
        for name <- ~w(AAA.EXE BBB.EXE NANSI.SYS ZZZ.EXE), into: %{} do
          {"FDOS/BIN/" <> name, name}
        end
        |> Map.put("FDOS/BIN/HimemX.exe", "HIMEMX")

      image = Path.join(dir, "c.img")

      Image.build!(files, %{mbr: :binary.copy(<<0>>, 512)}, image,
        fat: 16,
        size_mib: 16,
        boot_files: ~w(FDOS/BIN/HIMEMX.EXE FDOS/BIN/NANSI.SYS)
      )

      {listing, 0} =
        System.cmd("mdir", ["-b", "-i", image <> "@@1048576", "::/FDOS/BIN"],
          env: [{"MTOOLS_SKIP_CHECK", "1"}]
        )

      names = listing |> String.split("\n", trim: true) |> Enum.map(&Path.basename/1)

      assert Enum.take(names, 2) == ~w(HIMEMX.EXE NANSI.SYS)
      assert Enum.sort(names) == ~w(AAA.EXE BBB.EXE HIMEMX.EXE NANSI.SYS ZZZ.EXE)
    end

    test "the same files make the same image, byte for byte, whenever it is built", %{
      tmp_dir: dir
    } do
      source = Path.join(dir, "MEM.EXE")
      File.write!(source, "MZ")

      files = %{"FDOS/BIN/MEM.EXE" => {:file, source}, "README.TXT" => "hello\r\n"}
      boot = %{mbr: :binary.copy(<<0>>, 512)}
      first = Path.join(dir, "a.img")
      second = Path.join(dir, "b.img")

      Image.build!(files, boot, first, fat: 16, size_mib: 16)
      # FAT keeps times to two seconds: a later build lands on a later stamp.
      Process.sleep(2_100)
      Image.build!(files, boot, second, fat: 16, size_mib: 16)

      assert File.read!(first) == File.read!(second)
    end
  end

  describe "the boot files" do
    setup do
      %{
        paths: [
          "C:\\FDOS\\BIN",
          "C:\\FDOS\\LINKS",
          "C:\\DEVEL\\DJGPP\\BIN",
          "C:\\DEVEL\\FPC\\BIN"
        ]
      }
    end

    test "FDCONFIG.SYS is FreeDOS's own sample without the menu, starting FreeCOM on FDAUTO.BAT" do
      config = Image.fdconfig()

      # JEMMEX with EMS crashes v86 ("CS selector is invalid"); HimemX + JEMM386 boots.
      assert config =~ "DEVICE=C:\\FDOS\\BIN\\HIMEMX.EXE"
      assert config =~ "DEVICE=C:\\FDOS\\BIN\\JEMM386.EXE X=TEST"
      refute config =~ "JEMMEX"
      assert config =~ "DOS=HIGH"
      assert config =~ "DOS=UMB"
      assert config =~ "DEVICEHIGH=C:\\FDOS\\BIN\\NANSI.SYS"

      assert config =~
               "SHELLHIGH=C:\\FDOS\\BIN\\COMMAND.COM C:\\FDOS\\BIN /E:1024 /P=C:\\FDAUTO.BAT"

      refute config =~ "MENU"
      refute config =~ ~r/^\d+\?/m
      assert String.contains?(config, "\r\n")
      refute String.contains?(String.replace(config, "\r\n", ""), "\n")
    end

    test "FDAUTO.BAT sets up DOS, idles the CPU, greets and signals it is ready", %{paths: paths} do
      auto = Image.fdauto(paths, %{"DJGPP" => "C:\\DEVEL\\DJGPP\\DJGPP.ENV"})

      assert auto =~ "SET DOSDIR=C:\\FDOS"
      assert auto =~ "SET DOSDRV=C:"
      assert auto =~ "SET PATH=" <> Enum.join(paths, ";")
      assert auto =~ "SET DJGPP=C:\\DEVEL\\DJGPP\\DJGPP.ENV"
      assert auto =~ "FDAPM APMDOS"
      # A resident DPMI host: FASM and others need one and do not load their own.
      assert auto =~ "CWSDPMI -p"
      # Plain CTMOUSE: with /O (wheel detection) it does not install on v86's PS/2 mouse.
      assert auto =~ "CTMOUSE > NUL"
      refute auto =~ "CTMOUSE /O"
      assert auto =~ "TYPE C:\\RHC\\BANNER.ANS"
      assert auto =~ "ECHO RHC-READY > COM1"
    end

    test "FDAUTO.BAT runs a test script only when a test disk is there, and last", %{paths: p} do
      auto = Image.fdauto(p, %{})
      lines = auto |> String.split("\r\n", trim: true)

      assert List.last(lines) == "IF EXIST D:\\RUNTEST.BAT CALL D:\\RUNTEST.BAT"
    end
  end
end
