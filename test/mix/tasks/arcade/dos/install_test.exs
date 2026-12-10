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

    test "the other folders go where FreeDOS's own fdnpkg.cfg puts them" do
      assert Install.target("GAMES/BLKDROP/BLKDROP.EXE") == {:copy, "GAMES/BLKDROP/BLKDROP.EXE"}
      assert Install.target("DEVEL/FPC/BIN/FPC.EXE") == {:copy, "DEVEL/FPC/BIN/FPC.EXE"}
      assert Install.target("PROGS/PGME/PGME.EXE") == {:copy, "PGME/PGME.EXE"}
      assert Install.target("GUI/OPENGEM/GEM.BAT") == {:copy, "OPENGEM/GEM.BAT"}
      assert Install.target("ROOT/X.TXT") == {:copy, "X.TXT"}
      assert Install.target("APPS/GRAFX2/GRAFX2.EXE") == {:copy, "APPS/GRAFX2/GRAFX2.EXE"}
      assert Install.target("EDIT/BLOCEK/BLOCEK.EXE") == {:copy, "APPS/BLOCEK/BLOCEK.EXE"}
      assert Install.target("SOUND/X/X.EXE") == {:copy, "APPS/X/X.EXE"}
      assert Install.target("ARCHIVER/X/X.EXE") == {:copy, "UTIL/X/X.EXE"}
      assert Install.target("UNIX/X/X.EXE") == {:copy, "UTIL/X/X.EXE"}
      assert Install.target("UTIL/ANSIMAT/ANSIMAT.EXE") == {:copy, "UTIL/ANSIMAT/ANSIMAT.EXE"}
      assert Install.target("BOOT/X/X.EXE") == {:copy, "UTIL/X/X.EXE"}
      assert Install.target("UTILS/X/X.EXE") == {:copy, "UTILS/X/X.EXE"}
      assert Install.target("NET/X/X.EXE") == {:copy, "NET/X/X.EXE"}
      assert Install.target("NETWORK/X/X.EXE") == {:copy, "NET/X/X.EXE"}
      assert Install.target("EMULATOR/X/X.EXE") == {:copy, "EMULATOR/X/X.EXE"}
      assert Install.target("DRIVERS/X/X.SYS") == {:copy, "FDOS/DRIVERS/X/X.SYS"}
    end

    test "a folder fdnpkg.cfg does not know fails the build instead of being guessed" do
      assert_raise ArgumentError, ~r/WHATEVER/, fn -> Install.target("WHATEVER/X.EXE") end
    end

    test "a ready launcher joins the others in the links folder" do
      assert Install.target("BATLINKS/BLKDROP.BAT") == {:copy, "FDOS/LINKS/BLKDROP.BAT"}
      assert Install.target("BATLINK/X.BAT") == {:copy, "FDOS/LINKS/X.BAT"}
    end

    test "a link file becomes a generated .COM launcher, and the source tree stays off the drive" do
      assert Install.target("LINKS/GRAFX2.BAT") == {:link, "FDOS/LINKS/GRAFX2.COM"}
      assert Install.target("SOURCE/GRAFX2/SOURCES.ZIP") == :skip
    end

    test "folder names are matched without regard to case" do
      assert Install.target("bin/mem.exe") == {:copy, "FDOS/bin/mem.exe"}
      assert Install.target("links/x.bat") == {:link, "FDOS/LINKS/x.COM"}
    end
  end

  describe "a generated launcher" do
    @code "LAUNCH"

    test "is the launcher code followed by the full path of the program the link names" do
      assert Install.launcher(@code, "apps\\grafx2\\bin\\grafx2.exe \r\n") ==
               "LAUNCHC:\\APPS\\GRAFX2\\BIN\\GRAFX2.EXE\0"
    end

    test "accepts forward slashes and a leading separator" do
      assert Install.launcher(@code, "/devel/nasm/nasm.exe") ==
               "LAUNCHC:\\DEVEL\\NASM\\NASM.EXE\0"
    end

    test "maps the program's folder through fdnpkg.cfg, as the installer does" do
      assert Install.launcher(@code, "edit\\mined\\mined.exe") ==
               "LAUNCHC:\\APPS\\MINED\\MINED.EXE\0"

      assert Install.launcher(@code, "util\\b64\\b64.exe") == "LAUNCHC:\\UTIL\\B64\\B64.EXE\0"
      assert Install.launcher(@code, "bin\\x.exe") == "LAUNCHC:\\FDOS\\BIN\\X.EXE\0"
    end

    test "refuses a link that names nothing" do
      assert_raise ArgumentError, fn -> Install.launcher(@code, "  \r\n") end
    end
  end

  describe "the drive plan" do
    test "maps every file of every package, launchers included" do
      plan =
        Install.plan(
          [
            {"mem", [{"BIN/MEM.EXE", "MZ1"}, {"SOURCE/MEM/X.ZIP", "PK"}]},
            {"grafx2", [{"LINKS/GRAFX2.BAT", "apps\\grafx2\\bin\\grafx2.exe"}]}
          ],
          "LAUNCH"
        )

      assert plan["FDOS/BIN/MEM.EXE"] == {"mem", "MZ1"}
      assert {"grafx2", launcher} = plan["FDOS/LINKS/GRAFX2.COM"]
      assert launcher == "LAUNCHC:\\APPS\\GRAFX2\\BIN\\GRAFX2.EXE\0"
      assert map_size(plan) == 2
    end

    test "a link that names its program without an extension starts the .COM or .EXE that is there" do
      plan =
        Install.plan(
          [{"row4", [{"GAMES/ROW4/ROW4T.COM", "MZ"}, {"LINKS/ROW4T.BAT", "games\\row4\\row4t"}]}],
          "LAUNCH"
        )

      assert {"row4", "LAUNCHC:\\GAMES\\ROW4\\ROW4T.COM\0"} = plan["FDOS/LINKS/ROW4T.COM"]
    end

    test "two packages writing the same file with the same bytes is fine" do
      plan = Install.plan([{"a", [{"DOC/COPYING", "GPL"}]}, {"b", [{"DOC/COPYING", "GPL"}]}], "")

      assert plan["FDOS/DOC/COPYING"] == {"a", "GPL"}
    end

    test "two packages writing the same file with different bytes fails the build" do
      error =
        assert_raise RuntimeError, fn ->
          Install.plan([{"a", [{"BIN/X.EXE", "one"}]}, {"b", [{"BIN/X.EXE", "two"}]}], "")
        end

      assert error.message =~ "FDOS/BIN/X.EXE"
      assert error.message =~ "a"
      assert error.message =~ "b"
    end

    test "the same path in different case is the same file on FAT" do
      assert_raise RuntimeError, fn ->
        Install.plan([{"a", [{"BIN/X.EXE", "one"}]}, {"b", [{"bin/x.exe", "two"}]}], "")
      end
    end
  end
end
