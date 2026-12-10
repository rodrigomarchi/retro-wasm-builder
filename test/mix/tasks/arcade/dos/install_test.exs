defmodule Mix.Tasks.Arcade.Dos.InstallTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.Install

  describe "where a package file lands on C:" do
    test "the system folders go under the DOS directory" do
      assert Install.target("BIN/MEM.EXE") == {:copy, "FDOS/BIN/MEM.EXE"}
      assert Install.target("DOC/MEM/README.TXT") == {:copy, "FDOS/DOC/MEM/README.TXT"}
      assert Install.target("HELP/MEM.EN") == {:copy, "FDOS/HELP/MEM.EN"}
      assert Install.target("NLS/MEM.DE") == {:copy, "FDOS/NLS/MEM.DE"}
      assert Install.target("CPI/EGA.CPX") == {:copy, "FDOS/CPI/EGA.CPX"}
      assert Install.target("APPINFO/MEM.LSM") == {:copy, "FDOS/APPINFO/MEM.LSM"}
    end

    test "a program's own folder goes to the root of the drive" do
      assert Install.target("GAMES/BLKDROP/BLKDROP.EXE") == {:copy, "GAMES/BLKDROP/BLKDROP.EXE"}
      assert Install.target("DEVEL/FPC/BIN/FPC.EXE") == {:copy, "DEVEL/FPC/BIN/FPC.EXE"}
    end

    test "a ready launcher joins the others in the links folder" do
      assert Install.target("BATLINKS/BLKDROP.BAT") == {:copy, "FDOS/LINKS/BLKDROP.BAT"}
    end

    test "a link file becomes a generated launcher, and the source tree stays off the drive" do
      assert Install.target("LINKS/GRAFX2.BAT") == {:link, "FDOS/LINKS/GRAFX2.BAT"}
      assert Install.target("SOURCE/GRAFX2/SOURCES.ZIP") == :skip
    end

    test "folder names are matched without regard to case" do
      assert Install.target("bin/mem.exe") == {:copy, "FDOS/bin/mem.exe"}
      assert Install.target("links/x.bat") == {:link, "FDOS/LINKS/x.bat"}
    end
  end

  describe "a generated launcher" do
    test "runs the program the link names, with the user's arguments, in DOS line endings" do
      assert Install.launcher("apps\\grafx2\\bin\\grafx2.exe \r\n") ==
               "@ECHO OFF\r\nC:\\APPS\\GRAFX2\\BIN\\GRAFX2.EXE %1 %2 %3 %4 %5 %6 %7 %8 %9\r\n"
    end

    test "accepts forward slashes and a leading separator" do
      assert Install.launcher("/devel/nasm/nasm.exe") ==
               "@ECHO OFF\r\nC:\\DEVEL\\NASM\\NASM.EXE %1 %2 %3 %4 %5 %6 %7 %8 %9\r\n"
    end

    test "refuses a link that names nothing" do
      assert_raise ArgumentError, fn -> Install.launcher("  \r\n") end
    end
  end

  describe "the drive plan" do
    test "maps every file of every package, launchers included" do
      plan =
        Install.plan([
          {"mem", [{"BIN/MEM.EXE", "MZ1"}, {"SOURCE/MEM/X.ZIP", "PK"}]},
          {"grafx2", [{"LINKS/GRAFX2.BAT", "apps\\grafx2\\bin\\grafx2.exe"}]}
        ])

      assert plan["FDOS/BIN/MEM.EXE"] == {"mem", "MZ1"}
      assert {"grafx2", launcher} = plan["FDOS/LINKS/GRAFX2.BAT"]
      assert launcher =~ "C:\\APPS\\GRAFX2\\BIN\\GRAFX2.EXE"
      assert map_size(plan) == 2
    end

    test "two packages writing the same file with the same bytes is fine" do
      plan = Install.plan([{"a", [{"DOC/COPYING", "GPL"}]}, {"b", [{"DOC/COPYING", "GPL"}]}])

      assert plan["FDOS/DOC/COPYING"] == {"a", "GPL"}
    end

    test "two packages writing the same file with different bytes fails the build" do
      error =
        assert_raise RuntimeError, fn ->
          Install.plan([{"a", [{"BIN/X.EXE", "one"}]}, {"b", [{"BIN/X.EXE", "two"}]}])
        end

      assert error.message =~ "FDOS/BIN/X.EXE"
      assert error.message =~ "a"
      assert error.message =~ "b"
    end

    test "the same path in different case is the same file on FAT" do
      assert_raise RuntimeError, fn ->
        Install.plan([{"a", [{"BIN/X.EXE", "one"}]}, {"b", [{"bin/x.exe", "two"}]}])
      end
    end
  end
end
