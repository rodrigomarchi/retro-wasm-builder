defmodule Mix.Tasks.Arcade.Atarist.Release do
  @moduledoc """
  What the Atari ST PC is built from, each pinned by SHA-256:

  - **EstyJS 2.0** (GPL-2 or later), Kai Eckert's Atari ST emulator in plain
    JavaScript, at a commit, used unmodified (its emulator scripts; our page
    replaces its own);
  - **EmuTOS 1.4** (GPL-2), the free TOS the emulator boots: the ROM EstyJS
    ships is byte for byte the project's own 256k US image, and the source of
    that release ships beside the PC;
  - **the programs**, each from its author's own download, with the sentence
    of the author's terms that lets anyone share it (`programs/0`). Each is
    put on a floppy of its own, in its AUTO folder, so it starts as the disk
    boots; an author's whole disk is copied as it is.
  """

  @estyjs_commit "a4c46095cf99603d9a2ee29ec1185fac1a5379ed"
  @estyjs_sha256 "1316095029fb7392aee25875de58128fed058f9925c70360901e841bbcaee1ef"
  @emutos "1.4"
  @emutos_src_url "https://downloads.sourceforge.net/project/emutos/emutos/1.4/emutos-src-1.4.tar.gz"
  @emutos_src_sha256 "98977ab2593d9ab81d6fcf9629f6781369912e3fe05c224a35147d5665749702"
  @rom_sha256 "f1fe68360db345551231791edc6a7769e825edadf3632f59b10f3b2100ed75b3"

  @collins "https://github.com/geekychris/atari_st_games/releases/download/games-2026-10-30/"
  @collins_terms {"MIT licensed, same as the originals (see LICENSE)",
                  "https://github.com/geekychris/atari_st_games"}

  @programs [
    %{
      id: "uranus",
      name: "Uranus Lander",
      author: "Chris Collins",
      url: @collins <> "uranus_lander-atari.zip",
      sha256: "2ec557a6298329f62af780d4bd05322abd02d0039d59fb0d842ea405654d3f1c",
      take: {:auto, "URANUS/URANUS.PRG"},
      terms: @collins_terms
    },
    %{
      id: "nova",
      name: "Nova Defense",
      author: "Chris Collins",
      url: @collins <> "nova_defense-atari.zip",
      sha256: "e7bce16099f3ae508deb35b386bf9cba4c73f96379f2a14f8eb0b2366cb80c4b",
      take: {:auto, "NOVA/NOVA.PRG"},
      terms: @collins_terms
    },
    %{
      id: "frog",
      name: "Frank the Frog",
      author: "Chris Collins",
      url: @collins <> "frank_the_frog-atari.zip",
      sha256: "d3ab9243c29f43f88fbfe249a3ebe73722e5d913a4eb8ebb8ee8808262f3b616",
      take: {:auto, "FROG/FROG.PRG"},
      terms: @collins_terms
    },
    %{
      id: "core",
      name: "CORE",
      author: "flindholm-lab",
      url: "https://github.com/flindholm-lab/CORE/releases/download/v1.0.0/core.prg",
      sha256: "dd49be239f08e621aeea8e65ca8ce5dcf49bf3413cf716d4541145fb51d906de",
      take: {:auto_file, "CORE.PRG"},
      terms:
        {"MIT License Copyright (c) 2026 flindholm-lab", "https://github.com/flindholm-lab/CORE"}
    },
    %{
      id: "rayoid",
      name: "Rayoïd",
      author: "Raymond Hill",
      url: "https://raw.githubusercontent.com/gorhill/rayoid/master/dist/RAYOID.PRG",
      sha256: "b44403c3fea6b75808799976cbc5598d8e6036476b00ef14a1cf45d7193ffc1f",
      take: {:auto_file, "RAYOID.PRG"},
      # Its menus read the arrows as keys; EstyJS sends them to the joystick.
      keys: :arrows,
      terms:
        {"This is free and unencumbered software released into the public domain.",
         "https://github.com/gorhill/rayoid/blob/master/LICENSE.md"}
    },
    %{
      id: "stepback",
      name: "Stepping Back",
      author: "Jean-Baptiste Queru (Djaybee) and the MegaBuSTers",
      url: "https://github.com/jbqueru/stepback/releases/download/20241209a/stepback.zip",
      sha256: "25d4326efb41ad048a62aba7c4fb339c7d620ff2c38d4ac7db2322f081b16d04",
      take: {:auto, "stepback/STEPBACK.PRG"},
      source: "stepback/src.zip",
      terms:
        {"licensed under the terms of the AGPL, version 3 or later",
         "https://github.com/jbqueru/stepback"}
    },
    %{
      id: "tstd0hmg",
      name: "TSTD0HMG",
      author: "Jean-Baptiste Queru (Djaybee) and the MegaBuSTers",
      url: "https://codeberg.org/jbqueru/tstd0hmg/releases/download/v1.1/tstd0hmg.zip",
      sha256: "9e8a3aab8aade49056cdb53cdecec4e8acf8b008c6239b63a9e608df38e6f3ce",
      take: {:auto, "tstd0hmg/TSTD0HMG.PRG"},
      source: "tstd0hmg/src.zip",
      terms:
        {"licensed under the terms of the AGPL, version 3 or later",
         "https://codeberg.org/jbqueru/tstd0hmg"}
    }
  ]

  # Programs tried and left out, each with why. STOS Basic programs get no
  # keyboard or joystick under EmuTOS: "STOS Basic compiler routines check
  # for input using undocumented and TOS-specific locations. Programs using
  # these routines work only with specific TOS versions, and not with EmuTOS"
  # (EmuTOS 1.4, doc/incompatible.txt).
  @excluded [
    %{
      id: "megastar",
      name: "Megastar",
      reason: "its MSA disk image does not start under EmuTOS in EstyJS"
    },
    %{
      id: "ballerburg",
      name: "Ballerburg",
      reason: "it needs the monochrome monitor; the PC shows the colour one"
    },
    %{
      id: "ballpark",
      name: "Ballpark (Andrew Oakley)",
      reason:
        "a STOS Basic program: under EmuTOS it gets no keyboard or joystick, so it cannot be played"
    },
    %{
      id: "squareoff",
      name: "Square Off (Andrew Oakley)",
      reason:
        "a STOS Basic program: under EmuTOS it gets no keyboard or joystick, and it stops with Error #032"
    }
  ]

  @doc "Programs tried and left out of the PC, each with the reason."
  @spec excluded() :: [map()]
  def excluded, do: @excluded

  @spec estyjs_commit() :: String.t()
  def estyjs_commit, do: @estyjs_commit

  @spec estyjs_url() :: String.t()
  def estyjs_url, do: "https://codeload.github.com/kaiec/EstyJS/tar.gz/#{@estyjs_commit}"

  @spec estyjs_sha256() :: String.t()
  def estyjs_sha256, do: @estyjs_sha256

  @spec estyjs_source_name() :: String.t()
  def estyjs_source_name, do: "EstyJS-#{String.slice(@estyjs_commit, 0, 7)}.tar.gz"

  @spec emutos() :: String.t()
  def emutos, do: @emutos

  @spec emutos_src_url() :: String.t()
  def emutos_src_url, do: @emutos_src_url

  @spec emutos_src_sha256() :: String.t()
  def emutos_src_sha256, do: @emutos_src_sha256

  @doc "The SHA-256 of EmuTOS 1.4's own etos256us.img, which EstyJS ships."
  @spec rom_sha256() :: String.t()
  def rom_sha256, do: @rom_sha256

  @doc """
  The programs, each with its download, how it is put on its disk
  (`{:auto, path_in_zip}`, `{:auto_file, name}` for a lone program file,
  `{:disk, image_in_zip}` copied as it is, `{:disk_auto, image, program}`
  copied with the program also in AUTO), the author's terms quoted with
  where they are, the source an AGPL program ships with, and `keys: :arrows`
  for one whose arrows are keys, not the joystick.
  """
  @spec programs() :: [map()]
  def programs, do: @programs
end
