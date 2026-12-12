defmodule Mix.Tasks.Arcade.Kolibrios.Floppy do
  @moduledoc """
  The KolibriOS PC's floppy: the project's own image with the few files whose
  redistribution no licence shows taken out, the same rule as the DOS PC
  (files an archive carries that are not its owner's to license are left
  out). Each file was read in the source of the pinned commit:

  - `GAMES/DESCENT` — a binary with no source in the tree and no licence,
    "2009 CH@YKIN EVGENY" inside;
  - `3D/CROWNSCR` — "Copyright(c) 2002-2004 Crown_s Soft. All rights
    reserved.", no grant;
  - `MEDIA/IMGF/` — binaries with no source, author or licence in the tree;
  - `RTFREAD` — embeds Borland's `litt.chr` font, "Copyright (c) 1987,1988
    Borland International";
  - `GAMES/REVERSI` — a port of "KReversi.java … Alex 'Kazuma' Garbagnati",
    whose terms are not given;
  - `GAMES/GOMOKU` and `GAMES/SUDOKU` — ports of third-party sources
    (sources.ru, sources.codenet.ru) whose terms are not given.

  The settings that point at them lose those lines, so no icon, menu item,
  Game Center entry or screensaver leads to a missing file. Nothing else
  changes: every other file is the project's, byte for byte.
  """

  @removed [
    "GAMES/DESCENT",
    "3D/CROWNSCR",
    "MEDIA/IMGF/IMGF",
    "MEDIA/IMGF/CEDG.OBJ",
    "MEDIA/IMGF/DITHER.OBJ",
    "MEDIA/IMGF/INVSOL.OBJ",
    "RTFREAD",
    "GAMES/REVERSI",
    "GAMES/GOMOKU",
    "GAMES/SUDOKU"
  ]
  @removed_dirs ["MEDIA/IMGF"]

  # How the settings name the removed programs (paths below /sys).
  @programs ~w(games/descent 3d/crownscr media/imgf/imgf rtfread games/reversi games/gomoku games/sudoku)

  @settings ~w(MENU.DAT GAMES.INI ICON.INI SYSTEM.INI ASSOC.INI)

  @doc "The files taken off the floppy, as paths on it."
  @spec removed() :: [String.t()]
  def removed, do: @removed

  @doc """
  Copy `source` to `dest` without the removed files, its settings cleaned.
  Needs mtools.
  """
  @spec remaster!(String.t(), String.t()) :: :ok
  def remaster!(source, dest) do
    File.cp!(source, dest)
    for path <- @removed, do: mtools!("mdel", ["-i", dest, "::/" <> path])
    for dir <- @removed_dirs, do: mtools!("mrd", ["-i", dest, "::/" <> dir])

    tmp = dest <> ".settings"
    File.mkdir_p!(tmp)

    for name <- @settings do
      file = Path.join(tmp, name)
      # -m keeps each file's date, so the same floppy comes out every time.
      mtools!("mcopy", ["-n", "-m", "-o", "-i", dest, "::/SETTINGS/" <> name, file])
      %{mtime: mtime} = File.stat!(file, time: :posix)
      File.write!(file, clean(name, File.read!(file)))
      File.touch!(file, mtime)
      mtools!("mcopy", ["-m", "-o", "-i", dest, file, "::/SETTINGS/" <> name])
    end

    File.rm_rf!(tmp)
    :ok
  end

  @doc """
  A settings file without what points at a removed program: a desktop icon
  (`ICON.INI`, its whole section), a screensaver in the `available` list
  (`SYSTEM.INI`), any other line (menu items, Game Center entries, file
  associations). Line endings are kept.
  """
  @spec clean(String.t(), String.t()) :: String.t()
  def clean("ICON.INI", text) do
    text
    |> String.split(~r/(?=^\[)/m)
    |> Enum.reject(&(String.starts_with?(&1, "[") and mentions?(&1)))
    |> Enum.join()
  end

  def clean("SYSTEM.INI", text) do
    Regex.replace(~r/^(available=)([^\r\n]*)/m, text, fn _, key, list ->
      key <> (list |> String.split("|") |> Enum.reject(&mentions?/1) |> Enum.join("|"))
    end)
  end

  def clean(_name, text) do
    text
    |> String.split(~r/(?<=\n)/)
    |> Enum.reject(&mentions?/1)
    |> Enum.join()
  end

  defp mentions?(text) do
    down = String.downcase(text)
    Enum.any?(@programs, &String.contains?(down, &1))
  end

  defp mtools!(tool, args) do
    case System.cmd(tool, args, stderr_to_stdout: true) do
      {_, 0} -> :ok
      {out, code} -> raise "#{tool} #{Enum.join(args, " ")} failed (#{code}): #{out}"
    end
  end
end
