defmodule Mix.Tasks.Arcade.Dos.TestDiskTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.TestDisk

  @moduletag :tmp_dir

  defp mtype(image, file) do
    {out, 0} =
      System.cmd("mtype", ["-i", "#{image}@@1048576", "::/" <> file],
        env: [{"MTOOLS_SKIP_CHECK", "1"}]
      )

    out
  end

  test "the test disk holds the script as D:\\RUNTEST.BAT, in DOS line endings, ending with RHC-DONE",
       %{tmp_dir: dir} do
    script = Path.join(dir, "system.bat")
    File.write!(script, "@ECHO OFF\nVER > COM1\n")
    image = Path.join(dir, "test.img")

    TestDisk.build!(script, image)

    assert mtype(image, "RUNTEST.BAT") ==
             "@ECHO OFF\r\nVER > COM1\r\nECHO RHC-DONE > COM1\r\n"
  end

  test "the script's fixtures, a folder beside it with its name, go to D:\\ too", %{tmp_dir: dir} do
    script = Path.join(dir, "langs.bat")
    File.write!(script, "TYPE D:\\HELLO.BAS > COM1\n")
    File.mkdir_p!(Path.join(dir, "langs"))
    File.write!(Path.join([dir, "langs", "hello.bas"]), "PRINT \"HELLO\"\n")
    image = Path.join(dir, "test.img")

    TestDisk.build!(script, image)

    assert mtype(image, "HELLO.BAS") == "PRINT \"HELLO\"\n"
  end
end
