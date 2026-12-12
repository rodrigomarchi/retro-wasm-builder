defmodule Mix.Tasks.Arcade.Kolibrios.FloppyTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Kolibrios.Floppy

  test "a desktop icon of a removed program loses its whole section" do
    text =
      "[rbmenu]\r\nProcesses=cpu\r\n[13]\r\nname=PIPES\r\npath=/SYS/GAMES/PIPES\r\n" <>
        "[14]\r\nname=SUDOKU\r\npath=/SYS/GAMES/SUDOKU\r\nx=0\r\n[16]\r\nname=MINE\r\n"

    assert Floppy.clean("ICON.INI", text) ==
             "[rbmenu]\r\nProcesses=cpu\r\n[13]\r\nname=PIPES\r\npath=/SYS/GAMES/PIPES\r\n" <>
               "[16]\r\nname=MINE\r\n"
  end

  test "a removed screensaver leaves the list, the others stay" do
    text =
      "[screensaver]\r\nprogram=/sys/demos/spiral\r\navailable=3d/crownscr|demos/web|demos/spiral\r\n"

    assert Floppy.clean("SYSTEM.INI", text) ==
             "[screensaver]\r\nprogram=/sys/demos/spiral\r\navailable=demos/web|demos/spiral\r\n"
  end

  test "menu items, Game Center entries and associations of removed programs go" do
    menu =
      "15 Gears              |3d/gears\r\n15 Crown Screensaver    |3d/crownscr\r\n03 RTF reader           |rtfread\r\n"

    games = "Sudoku=games/sudoku,25\r\nMine=games/mine,14\r\nReversi=games/reversi,103\r\n"

    assert Floppy.clean("MENU.DAT", menu) == "15 Gears              |3d/gears\r\n"
    assert Floppy.clean("GAMES.INI", games) == "Mine=games/mine,14\r\n"

    assert Floppy.clean("ASSOC.INI", "rtf=/sys/rtfread\r\ntxt=/sys/tinypad\r\n") ==
             "txt=/sys/tinypad\r\n"
  end

  test "only the files no licence lets us share are taken out" do
    assert Floppy.removed() == ~w(GAMES/DESCENT 3D/CROWNSCR MEDIA/IMGF/IMGF MEDIA/IMGF/CEDG.OBJ
             MEDIA/IMGF/DITHER.OBJ MEDIA/IMGF/INVSOL.OBJ RTFREAD GAMES/REVERSI GAMES/GOMOKU
             GAMES/SUDOKU)
  end
end
