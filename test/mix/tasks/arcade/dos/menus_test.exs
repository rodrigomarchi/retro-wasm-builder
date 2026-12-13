defmodule Mix.Tasks.Arcade.Dos.MenusTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildDos
  alias Mix.Tasks.Arcade.Dos.Menus

  setup do
    %{files: Menus.files(BuildDos.programs())}
  end

  defp menus(files), do: for({"PGME/" <> name, text} <- files, do: {name, text})

  test "one menu per category of the catalogue, every program on it", %{files: files} do
    programs = BuildDos.programs()
    categories = programs |> Enum.map(& &1.category) |> Enum.uniq()

    assert length(menus(files)) == length(categories)

    for program <- programs do
      menu = files["PGME/#{Menus.menu_id(program.category)}.MNU"]
      assert menu =~ "TITLE=#{program.title}\r\n", program.id
    end
  end

  test "a menu is PGME's INI: a [*] section naming it, then its items in its group", %{
    files: files
  } do
    menu = files["PGME/RHC-DESK.MNU"]
    assert menu =~ "[*]\r\n"
    assert menu =~ "TYPE=MENU\r\n"
    assert menu =~ "ID=RHC-DESK\r\n"
    assert menu =~ "TITLE=* Desktops\r\n"
    assert menu =~ "[OPENGEM]\r\n"
    assert menu =~ "FILE=C:\\RHC\\MENU\\OPENGEM.BAT\r\n"
    assert menu =~ "GROUP=RHC-DESK\r\n"
  end

  test "every item runs a batch of its own with the steps the program proof runs", %{files: files} do
    gcc = files["RHC/MENU/GCC.BAT"]
    assert gcc =~ "CD \\TEMP\r\n"
    assert gcc =~ "GCC -o hello.exe hello.c\r\nhello\r\nCD \\\r\n"

    elvis = files["RHC/MENU/ELVIS.BAT"]
    assert elvis == "@ECHO OFF\r\nC:\r\nCD C:\\APPS\\ELVIS\r\nELVIS\r\nCD \\\r\n"
  end

  test "a series' other episodes are items of their own", %{files: files} do
    assert files["PGME/RHC-ADVE.MNU"] =~ "TITLE=Zork II\r\n"
    assert files["RHC/MENU/ZORK3.BAT"] =~ "ZORK3\r\n"
  end

  test "a program that only prints waits for a key; the others come straight back", %{
    files: files
  } do
    prog = files["PGME/RHC-PROG.MNU"]
    assert prog =~ ~r/\[GCC\][^\[]*WAIT=FOREVER/
    assert files["PGME/RHC-ACTI.MNU"] =~ ~r/\[KEEN1\][^\[]*WAIT=NO/
  end

  test "IDs are unique and fit PGME's eight characters", %{files: files} do
    ids = for {"RHC/MENU/" <> name, _} <- files, do: Path.rootname(name)
    assert ids == Enum.uniq(ids)
    assert Enum.all?(ids, &(String.length(&1) <= 8))
    assert Enum.all?(menus(files), fn {name, _} -> String.length(Path.rootname(name)) <= 8 end)
  end

  test "FreeDOS's own menus leave the drive; PGME's other files stay" do
    files = %{
      "PGME/FD-GAMES.MNU" => "x",
      "PGME/fd-gui.mnu" => "x",
      "PGME/ETERNITY.MNU" => "x",
      "PGME/PGME.EXE" => "MZ"
    }

    assert Map.keys(Menus.drop_defaults(files)) |> Enum.sort() ==
             ["PGME/ETERNITY.MNU", "PGME/PGME.EXE"]
  end
end
