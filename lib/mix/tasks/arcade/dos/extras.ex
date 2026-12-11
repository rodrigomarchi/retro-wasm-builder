defmodule Mix.Tasks.Arcade.Dos.Extras do
  @moduledoc """
  The programs on the DOS PC's C: that are not FreeDOS packages: classic DOS
  games and tools whose owners' own published terms already let anyone pass
  them on at no charge — free software, freeware with a written grant, and
  shareware episodes whose distribution terms allow it. Nobody was asked for a
  permission the published terms do not already give.

  Each title records where its terms are written and the sentence that grants
  redistribution, quoted; the licence file of the PC prints both
  (`Dos.Licenses.extra_block/2`). Every download is pinned by SHA-256.

  - `kind`: `:free` (an open licence), `:freeware`, `:shareware`, or
    `:no_charge` for Epic's own terms, which allow passing a program on at no
    charge but forbid calling it "freeware" — what the catalogue shows.
  - `texts`: full licence texts (`priv/licenses/texts`) the terms name.
  - `downloads`: `file` (name in the cache), `url`, `sha256`, and how it lands:
    `{:zip, layout}` unpacks it, `layout` mapping each path prefix inside the
    archive to a folder on C: (`""` matches everything); `{:nested_zip,
    member, layout}` does the same for an archive inside it; `{:shr, member,
    layout}` lays the files of an Apogee installer's `.SHR` (`Dos.Shr`); `{:file, dest}`
    copies it as one file. Inside a zip, a path no prefix maps fails the build,
    except those `exclude` names (`Regex`), which stay off C: — never a file of
    the program, only material the archive carries that is not ours to pass on.
  - `licence_files`: paths on C: whose text the licence file quotes in full.
  - `sources`: what is published beside the PC as the source (`{:download,
    file}` for a downloaded archive, `{:zip_tree, download, prefix}` for the
    tree under `prefix` of a downloaded zip, repacked without `exclude`).
  - `commands`: the names typed at the prompt, each with its `title` (the
    games are listed by `GAMES`): `dir` (entered before running, and left
    after), `run` (the program and its arguments) and, when the PC has to be
    put back as it was, `after`.
  """

  @type layout :: [{String.t(), String.t()}]
  @type download :: %{
          file: String.t(),
          url: String.t(),
          sha256: String.t(),
          unpack:
            {:zip, layout()}
            | {:nested_zip, String.t(), layout()}
            | {:shr, String.t(), layout()}
            | {:file, String.t()}
            | :none
        }
  @type command :: %{
          optional(:after) => String.t(),
          name: String.t(),
          title: String.t(),
          dir: String.t() | nil,
          run: String.t()
        }
  @type extra :: %{
          id: String.t(),
          title: String.t(),
          kind: :free | :freeware | :shareware | :no_charge,
          texts: [String.t()],
          owner: String.t(),
          licence: String.t(),
          grant: String.t(),
          terms: String.t(),
          downloads: [download()],
          exclude: [Regex.t()],
          licence_files: [String.t()],
          sources: [{:download, String.t()} | {:zip_tree, String.t(), String.t()}],
          commands: [command()]
        }

  # Tried with the resident CWSDPMI unloaded and JEMM386 at MAX=32M (which lets
  # the host start): the program then stops on Borland Pascal's protected-mode
  # "Runtime error 200", which TP7P5FIX (real mode only) does not reach.
  @borland_pmode "a Borland Pascal protected-mode program (RTM, DPMI16BI.OVL): it refuses the " <>
                   "resident CWSDPMI, and without it stops on \"Runtime error 200\"; the fix would " <>
                   "patch the program, and its files stay as released"

  # Apogee's VENDOR.DOC, in every shareware episode it distributed.
  @apogee_vendor "Everyone can -- and is encouraged! -- to copy, upload and generally pass around " <>
                   "this Program without charging for it."

  @redwood_hang "stops as it starts on this PC, with nothing on the screen, also without BLASTER " <>
                  "and without the mouse driver"

  @apogee_2009 "https://legacy.3drealms.com/news/2009/03/several_old_games_released_as_freeware.html"
  @apogee_gpl "the source for these other games, so it's all been GPL'ed, and you can check it all out for free!"
  @borland ~r{(^|/)TURBO\.(COM|MSG)$}i

  @extras [
    %{
      id: "zork",
      title: "Zork I, II and III",
      kind: :free,
      owner: "Infocom; Microsoft (Activision) since 2025",
      licence: "MIT",
      texts: [],
      grant:
        "Permission is hereby granted, free of charge, to any person obtaining a copy of this software " <>
          "and associated documentation files (the \"Software\"), to deal in the Software without restriction",
      terms: "https://github.com/historicalsource/zork1/blob/master/LICENSE",
      downloads: [
        %{
          file: "zork1.z3",
          url:
            "https://raw.githubusercontent.com/historicalsource/zork1/97b7b3d68c075dd9af7da499c3e9690ada3471fd/COMPILED/zork1.z3",
          sha256: "37084966477dff679282de42974b2077156b1bd68fad92a65d4ea94d8eb64d79",
          unpack: {:file, "GAMES/ZORK/ZORK1.Z3"}
        },
        %{
          file: "zork2.z3",
          url:
            "https://raw.githubusercontent.com/historicalsource/zork2/3da9661098809788a99cef00f00c865c6c204f96/COMPILED/zork2.z3",
          sha256: "3ae7d5558943e9721f3e4b273c8a7faec1a03a604e1ae4ee1cde472c21cb24ac",
          unpack: {:file, "GAMES/ZORK/ZORK2.Z3"}
        },
        %{
          file: "zork3.z3",
          url:
            "https://raw.githubusercontent.com/historicalsource/zork3/3ec9ed412b5f3cafe65d83c727d07db1fe4a86a8/COMPILED/zork3.z3",
          sha256: "b637a242865d059890184164ce8dec28554cc80901dcbf26c740b2d1ed0d4eb8",
          unpack: {:file, "GAMES/ZORK/ZORK3.Z3"}
        },
        %{
          file: "zork-LICENSE",
          url:
            "https://raw.githubusercontent.com/historicalsource/zork1/97b7b3d68c075dd9af7da499c3e9690ada3471fd/LICENSE",
          sha256: "98a96c38494df4963951e32b81ec4effebe4c8a812ab8d9e7d185d59e86fe2fc",
          unpack: {:file, "GAMES/ZORK/LICENSE.TXT"}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/ZORK/LICENSE.TXT"],
      sources: [],
      commands: [
        %{
          name: "ZORK1",
          title: "Zork I: The Great Underground Empire",
          dir: "GAMES/ZORK",
          run: "C:\\GAMES\\FROTZ\\FROTZ.EXE ZORK1.Z3"
        },
        %{
          name: "ZORK2",
          title: "Zork II: The Wizard of Frobozz",
          dir: "GAMES/ZORK",
          run: "C:\\GAMES\\FROTZ\\FROTZ.EXE ZORK2.Z3"
        },
        %{
          name: "ZORK3",
          title: "Zork III: The Dungeon Master",
          dir: "GAMES/ZORK",
          run: "C:\\GAMES\\FROTZ\\FROTZ.EXE ZORK3.Z3"
        }
      ]
    },
    %{
      id: "gwbasic",
      title: "GW-BASIC",
      kind: :free,
      owner: "Microsoft; rebuilt from its released source by TK Chia",
      licence: "MIT",
      texts: [],
      grant:
        "Permission is hereby granted, free of charge, to any person obtaining a copy of this software " <>
          "and associated documentation files (the \"Software\"), to deal in the Software without restriction",
      terms: "https://codeberg.org/tkchia/GW-BASIC/src/tag/20261005/LICENSE",
      downloads: [
        %{
          file: "GWB26A05.ZIP",
          url: "https://codeberg.org/tkchia/GW-BASIC/releases/download/20261005/GWB26A05.ZIP",
          sha256: "077e4b36c079fecbd127cc85a01ce6b4d6ad9e8546c7e6a6d43e5c3a37243d6b",
          unpack: {:zip, [{"DEVEL/GWBASIC/", "DEVEL/GWBASIC/"}]}
        },
        %{
          file: "gwbasic-LICENSE",
          url: "https://codeberg.org/tkchia/GW-BASIC/raw/tag/20261005/LICENSE",
          sha256: "9906940f61b1f0b533fa7d99baf55178b2808fbe113ea51dfbfad8572ccd5f2b",
          unpack: {:file, "DEVEL/GWBASIC/LICENSE.TXT"}
        },
        %{
          file: "gw-basic-20261005.tar.gz",
          url: "https://codeberg.org/tkchia/GW-BASIC/archive/20261005.tar.gz",
          sha256: "ef2d5be83ef079755d2faf2fa875b2b275e82bed4a61435d33ca09ad0e92bced",
          unpack: :none
        }
      ],
      exclude: [],
      licence_files: ["DEVEL/GWBASIC/LICENSE.TXT"],
      sources: [{:download, "gw-basic-20261005.tar.gz"}],
      commands: [
        %{name: "GWBASIC", title: "GW-BASIC", dir: nil, run: "C:\\DEVEL\\GWBASIC\\GWBASIC.EXE"}
      ]
    },
    %{
      id: "kroz",
      title: "Kroz (the series)",
      kind: :free,
      owner: "Apogee Software (Scott Miller)",
      licence: "GPL (source released 2009) and freeware",
      texts: ["GPL-2.0.txt"],
      grant: @apogee_gpl,
      terms: @apogee_2009,
      downloads: [
        %{
          file: "krozfree.zip",
          url:
            "http://web.archive.org/web/20201123055138id_/ftp://ftp.3drealms.com/freeware/krozfree.zip",
          sha256: "478ae1a74a8e77420b9aae74581825f3784d9fc6f2fee6185567935fb537a245",
          unpack:
            {:zip,
             [
               {"readme.txt", "GAMES/KROZ/README.TXT"},
               {"1987 - Kingdom Of Kroz/", "GAMES/KROZ/KINGDOM/"},
               {"1988 - Caverns Of Kroz/", "GAMES/KROZ/CAVERNS/"},
               {"1989 - Castle Of Kroz/", "GAMES/KROZ/CASTLE/"},
               {"1989 - Dungeons Of Kroz/", "GAMES/KROZ/DUNGEONS/"},
               {"1990 - Caverns Of Kroz 2/", "GAMES/KROZ/CAVERNS2/"},
               {"1990 - Dungeons Of Kroz 2/", "GAMES/KROZ/DUNGEON2/"},
               {"1990 - Hints For Kroz/", "GAMES/KROZ/HINTS/"},
               {"1990 - Kingdom Of Kroz 2/", "GAMES/KROZ/KINGDOM2/"},
               {"1990 - Shrine Of Kroz/", "GAMES/KROZ/SHRINE/"},
               {"1990 - Super Kroz Trilogy/1990 - Return To Kroz/", "GAMES/KROZ/RETURN/"},
               {"1990 - Super Kroz Trilogy/1990 - Temple Of Kroz/", "GAMES/KROZ/TEMPLE/"},
               {"1990 - Super Kroz Trilogy/1990 - The Final Crusade Of Kroz/",
                "GAMES/KROZ/CRUSADE/"},
               {"1990 - The Lost Adventures Of Kroz/", "GAMES/KROZ/LOST/"},
               {"source/", nil}
             ]}
        }
      ],
      exclude: [@borland],
      licence_files: ["GAMES/KROZ/README.TXT"],
      sources: [{:zip_tree, "krozfree.zip", "source/"}],
      # Dungeons of Kroz and Dungeons of Kroz II stay on C: with the rest of the
      # release, but get no command: on this PC their monsters reach the hero
      # within a fraction of a second of level 1, faster than anyone can play.
      commands: [
        %{
          name: "KINGDOM",
          title: "Kingdom of Kroz",
          dir: "GAMES/KROZ/KINGDOM",
          run: "KINGDOM.COM"
        },
        %{
          name: "CAVERNS",
          title: "Caverns of Kroz",
          dir: "GAMES/KROZ/CAVERNS",
          run: "CAVERNS.COM"
        },
        %{name: "CASTLE", title: "Castle of Kroz", dir: "GAMES/KROZ/CASTLE", run: "CASTLE.EXE"},
        %{
          name: "KINGDOM2",
          title: "Kingdom of Kroz II",
          dir: "GAMES/KROZ/KINGDOM2",
          run: "KINGDOM.EXE"
        },
        %{
          name: "CAVERNS2",
          title: "Caverns of Kroz II",
          dir: "GAMES/KROZ/CAVERNS2",
          run: "CAVERNS.EXE"
        },
        %{name: "SHRINE", title: "Shrine of Kroz", dir: "GAMES/KROZ/SHRINE", run: "SHRINE.EXE"},
        %{name: "RETURN", title: "Return to Kroz", dir: "GAMES/KROZ/RETURN", run: "RETURN.EXE"},
        %{name: "TEMPLE", title: "Temple of Kroz", dir: "GAMES/KROZ/TEMPLE", run: "TEMPLE.EXE"},
        %{
          name: "CRUSADE",
          title: "The Final Crusade of Kroz",
          dir: "GAMES/KROZ/CRUSADE",
          run: "CRUSADE.EXE"
        },
        %{
          name: "LOSTKROZ",
          title: "The Lost Adventures of Kroz",
          dir: "GAMES/KROZ/LOST",
          run: "LOST.EXE"
        },
        %{name: "KROZHINT", title: "Hints for Kroz", dir: "GAMES/KROZ/HINTS", run: "KROZHINT.EXE"}
      ]
    },
    %{
      id: "titanic",
      title: "Beyond the Titanic",
      kind: :free,
      owner: "Apogee Software (Scott Miller)",
      licence: "GPL (source released 2009) and freeware",
      texts: ["GPL-2.0.txt"],
      grant: @apogee_gpl,
      terms: @apogee_2009,
      downloads: [
        %{
          file: "tit_free.zip",
          url:
            "http://web.archive.org/web/20201123055123id_/ftp://ftp.3drealms.com/freeware/tit_free.zip",
          sha256: "1dc82be77b92cca1cff8f30fe54d639651cdf2b95e3e70f306c8f03e5e3dad66",
          unpack: {:zip, [{"source/", nil}, {"", "GAMES/TITANIC/"}]}
        }
      ],
      exclude: [@borland],
      licence_files: ["GAMES/TITANIC/readme.txt"],
      sources: [{:zip_tree, "tit_free.zip", "source/"}],
      commands: [
        %{name: "TITANIC", title: "Beyond the Titanic", dir: "GAMES/TITANIC", run: "BEYOND.COM"}
      ]
    },
    %{
      id: "supernova",
      title: "Supernova",
      kind: :free,
      owner: "Apogee Software (Scott Miller)",
      licence: "GPL (source released 2009) and freeware",
      texts: ["GPL-2.0.txt"],
      grant: @apogee_gpl,
      terms: @apogee_2009,
      downloads: [
        %{
          file: "snova_fw.zip",
          url:
            "http://web.archive.org/web/20201123055120id_/ftp://ftp.3drealms.com/freeware/snova_fw.zip",
          sha256: "e6593841ade60e7b0f4d075be28db73b45e62a6600865a0a3ecad1038fe3a257",
          unpack: {:zip, [{"source/", nil}, {"", "GAMES/SNOVA/"}]}
        }
      ],
      exclude: [@borland],
      licence_files: ["GAMES/SNOVA/readme.txt"],
      sources: [{:zip_tree, "snova_fw.zip", "source/"}],
      commands: [%{name: "NOVA", title: "Supernova", dir: "GAMES/SNOVA", run: "NOVA.COM"}]
    },
    %{
      id: "zzt",
      title: "ZZT",
      kind: :no_charge,
      owner: "Epic MegaGames (Tim Sweeney)",
      licence: "Epic MegaGames Software License Agreement",
      texts: [],
      grant:
        "You may copy and/or distribute the Program only in its original, unaltered form, " <>
          "with all files included unmodified",
      terms: "https://www.classicdosgames.com/files/licenses/ZZT_Freeware_License.txt",
      downloads: [
        %{
          file: "zztfull.zip",
          url: "https://www.classicdosgames.com/files/games/epic/zztfull.zip",
          sha256: "fdf5a0f9f45c32447199aaad3d3caa5dbabcb6ec6a5f55cd954d060515488d5e",
          unpack: {:zip, [{"", "GAMES/ZZT/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/ZZT/license.txt"],
      sources: [],
      commands: [%{name: "ZZT", title: "ZZT", dir: "GAMES/ZZT", run: "ZZT.EXE"}]
    },
    %{
      id: "superzzt",
      title: "Super ZZT",
      kind: :no_charge,
      owner: "Epic MegaGames (Tim Sweeney)",
      licence: "Epic MegaGames Software License Agreement",
      texts: [],
      grant:
        "You may copy and/or distribute the Program only in its original, unaltered form, " <>
          "with all files included unmodified",
      terms: "https://museumofzzt.com/zgames/s/szzt.zip",
      downloads: [
        %{
          file: "szzt.zip",
          url: "https://museumofzzt.com/zgames/s/szzt.zip",
          sha256: "46a52bf88411ee39b441c6c125d8aac0f19ffbd7d650989b91c736498da99a68",
          unpack: {:zip, [{"", "GAMES/SUPERZZT/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/SUPERZZT/license.txt"],
      sources: [],
      commands: [
        %{name: "SUPERZZT", title: "Super ZZT", dir: "GAMES/SUPERZZT", run: "SUPERZ.EXE"}
      ]
    },
    %{
      id: "umoria",
      title: "Umoria 5.5.2",
      kind: :free,
      owner: "Robert A. Koeneke, James E. Wilson, David Grabiner and contributors",
      licence: "GPL-2.0 (5.5.2 relicensed by all its authors, free-moria 2008)",
      texts: ["GPL-2.0.txt"],
      grant:
        "started the free-moria project to re-license UMoria 5.5.2 under GPL-2 by obtaining " <>
          "permission from all the contributing authors. A year later they succeeded in their goal",
      terms: "https://github.com/dungeons-of-moria/umoria#license-information",
      downloads: [
        %{
          file: "m552-386.zip",
          url: "https://www.beej.us/moria/files/pc/80386-5.5.2/m552-386.zip",
          sha256: "c17e11311200eae60c45a9640e675d437bebde3c9d60fff8eeb9d68eb51eed3c",
          unpack: {:zip, [{"", "GAMES/MORIA/"}]}
        },
        %{
          file: "umoria-5.5.2.tar.gz",
          url: "https://github.com/dungeons-of-moria/umoria/archive/refs/tags/v5.5.2.tar.gz",
          sha256: "179f5e57d9538371ce40afa99e83a5b047ad3b644faf434f0a58065b847e01fe",
          unpack: :none
        }
      ],
      exclude: [],
      licence_files: [],
      sources: [{:download, "umoria-5.5.2.tar.gz"}],
      commands: [%{name: "MORIA", title: "Umoria", dir: "GAMES/MORIA", run: "UMORIA.EXE"}]
    },
    %{
      id: "logo",
      title: "Berkeley Logo (UCBLogo) 5.3",
      kind: :free,
      owner: "Brian Harvey and the University of California, Berkeley",
      licence:
        "GPL-2.0; the executables carry Zortech C++ library code, distributed with Zortech's permission",
      texts: ["GPL-2.0.txt"],
      grant:
        "This program is free software; you can redistribute it and/or modify it under the terms of " <>
          "the GNU General Public License as published by the Free Software Foundation",
      terms: "https://people.eecs.berkeley.edu/~bh/logo.html",
      downloads: [
        %{
          file: "blogo.exe",
          url: "https://people.eecs.berkeley.edu/~bh/downloads/blogo.exe",
          sha256: "5016ea9530e9645a67360945c3408083c01970a55ea83f5ee3c4691af70e426d",
          unpack: {:nested_zip, "INSTALLU.EXE", [{"UCBLOGO/", "DEVEL/UCBLOGO/"}]}
        }
      ],
      exclude: [],
      licence_files: [],
      sources: [{:download, "blogo.exe"}],
      commands: [
        %{
          name: "LOGO",
          title: "Berkeley Logo",
          dir: "DEVEL/UCBLOGO",
          run:
            "SET LOGOLIB=C:\\DEVEL\\UCBLOGO\\LOGOLIB\nSET LOGOHELP=C:\\DEVEL\\UCBLOGO\\HELPFILES\n" <>
              "SET JOVERC=C:\\DEVEL\\UCBLOGO\\JOVE\\JOVE.RC\nSET DESCRIBE=C:\\DEVEL\\UCBLOGO\\JOVE\\CMDS.DOC\n" <>
              "SET FG_DISPLAY=VGA12\nBL.EXE"
        }
      ]
    },
    %{
      id: "sopwith",
      title: "Sopwith: The Author's Edition",
      kind: :free,
      owner: "David L. Clark",
      licence: "GPL-2.0 or later (the 2003 release)",
      texts: ["GPL-2.0.txt"],
      grant:
        "This program is free software; you can redistribute it and/or modify it under the terms of " <>
          "the GNU General Public License as published by the Free Software Foundation",
      terms: "https://fragglet.github.io/sdl-sopwith/history4.html",
      downloads: [
        %{
          file: "swauth.zip",
          url: "https://fragglet.github.io/sdl-sopwith/original-files/swauth.zip",
          sha256: "e8a147911e3f0a1ed70e7914a4a48837a4f42ac3ae99d3c0c5d3a49eafcf6035",
          unpack: {:zip, [{"swauth/", "GAMES/SOPWITH/"}]}
        },
        %{
          file: "gplsrc.zip",
          url: "https://fragglet.github.io/sdl-sopwith/original-files/gplsrc.zip",
          sha256: "8d007dc92073a60db6242c92736637dc8ae3111c4646f5f1083f42b2d96b1678",
          unpack: :none
        }
      ],
      exclude: [],
      licence_files: [],
      sources: [{:download, "gplsrc.zip"}],
      commands: [%{name: "SOPWITH", title: "Sopwith", dir: "GAMES/SOPWITH", run: "SWAUTH.EXE -k"}]
    },
    %{
      id: "liero",
      title: "Liero 1.33",
      kind: :freeware,
      owner: "Joosa Riekkinen",
      licence: "WTFPL (data and binary); SMIX sound library BSD-3-Clause",
      texts: [],
      grant:
        "The original Liero data and binary files are copyright 1998 Joosa Riekkinen. " <>
          "They are, unless otherwise stated, available under the WTFPL license",
      terms: "https://www.liero.be/download/lierov133winxp.zip",
      downloads: [
        %{
          file: "lierov133winxp.zip",
          url: "https://www.liero.be/download/lierov133winxp.zip",
          sha256: "c1f0331d00ec983263a2d8c395947306eb590843883d2b81272201b6e3859112",
          unpack: {:zip, [{"", "GAMES/LIERO/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/LIERO/LICENSE.TXT"],
      sources: [],
      commands: [%{name: "LIERO", title: "Liero", dir: "GAMES/LIERO", run: "LIERO.EXE"}]
    },
    %{
      id: "kenslab",
      title: "Ken's Labyrinth",
      kind: :freeware,
      owner: "Ken Silverman",
      licence: "freeware (1999 release)",
      texts: [],
      grant: "You may copy this software freely.",
      terms: "https://www.classicdosgames.com/files/games/kensilverman/labfull.zip",
      downloads: [
        %{
          file: "labfull.zip",
          url: "https://www.classicdosgames.com/files/games/kensilverman/labfull.zip",
          sha256: "ec61402282596c6aeef52a711306b83d0c9cbf57d1e02d0d721f1b2a739cf6f2",
          unpack: {:zip, [{"", "GAMES/KENLAB/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/KENLAB/README.TXT"],
      sources: [],
      commands: [%{name: "KENLAB", title: "Ken's Labyrinth", dir: "GAMES/KENLAB", run: "KEN.EXE"}]
    },
    %{
      id: "jumpbump",
      title: "Jump 'n Bump",
      kind: :freeware,
      owner: "Brainchild Design",
      licence: "freeware",
      texts: [],
      grant:
        "We encourage you to spread this game to all your friends! You are also allowed to put this " <>
          "game on your homepage, on CD:s and magazines.",
      terms: "https://www.classicdosgames.com/files/games/brainchild/jumpbump.zip",
      downloads: [
        %{
          file: "jumpbump.zip",
          url: "https://www.classicdosgames.com/files/games/brainchild/jumpbump.zip",
          sha256: "0b8bc9ae25b19a8e5bf99376cf3fdb38a970dfde0ce842ede1c6220027c11238",
          unpack: {:zip, [{"", "GAMES/JUMPBUMP/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/JUMPBUMP/readme.txt"],
      sources: [],
      commands: [
        %{name: "JUMPBUMP", title: "Jump 'n Bump", dir: "GAMES/JUMPBUMP", run: "JUMPBUMP.EXE"}
      ]
    },
    %{
      id: "scorch",
      title: "Scorched Earth 1.5",
      kind: :shareware,
      owner: "Wendell Hicken",
      licence: "shareware",
      texts: [],
      grant:
        "Feel free to upload the shareware version of Scorch to your favorite local BBS, and share it " <>
          "with your friends.",
      terms: "https://www.whicken.com/scorch/",
      downloads: [
        %{
          file: "scorch15.zip",
          url: "https://www.whicken.com/scorch/scorch15.zip",
          sha256: "74cd3c4374fe9092484e8e5f9a55ecb863bae769c4f7a8714f4aa23239820969",
          unpack: {:zip, [{"", "GAMES/SCORCH/"}]}
        }
      ],
      exclude: [],
      licence_files: [],
      sources: [],
      commands: [
        %{name: "SCORCH", title: "Scorched Earth", dir: "GAMES/SCORCH", run: "SCORCH.EXE"}
      ]
    },
    %{
      id: "td2192",
      title: "Traffic Department 2192",
      kind: :freeware,
      owner: "John Pallett-Plowright (P2 Games)",
      licence: "Creative Commons Attribution-NoDerivs 3.0",
      texts: [],
      grant: "This work is licensed under the Creative Commons Attribution-NoDerivs 3.0 License.",
      terms: "http://creativecommons.org/licenses/by-nd/3.0/",
      downloads: [
        %{
          file: "td2192f.zip",
          url: "https://www.classicdosgames.com/files/games/p2/td2192f.zip",
          sha256: "d8a83b0c86823896b287a4828330930f83bd267d1d239f1657a20d011e92dc0f",
          unpack: {:zip, [{"", "GAMES/TD2192/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/TD2192/LICENSE.TXT"],
      sources: [],
      commands: [
        %{
          name: "TD1",
          title: "Traffic Department 2192: Episode 1",
          dir: "GAMES/TD2192",
          run: "TD1.EXE /sb"
        },
        %{
          name: "TD2",
          title: "Traffic Department 2192: Episode 2",
          dir: "GAMES/TD2192",
          run: "TD2.EXE /sb"
        },
        %{
          name: "TD3",
          title: "Traffic Department 2192: Episode 3",
          dir: "GAMES/TD2192",
          run: "TD3.EXE /sb"
        }
      ]
    },
    %{
      id: "pinball",
      title: "Epic Pinball (shareware)",
      kind: :shareware,
      owner: "Epic MegaGames",
      licence: "Epic MegaGames Software License Agreement (shareware)",
      texts: [],
      grant:
        "Epic allows and encourages bulletin board systems and online services to distribute the " <>
          "Program by modem as long as the General Terms and Conditions set forth above are complied with.",
      terms: "https://www.classicdosgames.com/files/games/epic/epicpn21.zip",
      downloads: [
        %{
          file: "epicpn21.zip",
          url: "https://www.classicdosgames.com/files/games/epic/epicpn21.zip",
          sha256: "7339deef5599b882eb7c87d77499a36ab795e6d6589e90b4799f0c029a998335",
          unpack: {:zip, [{"", "GAMES/PINBALL/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/PINBALL/LICENSE.DOC"],
      sources: [],
      commands: [
        %{name: "PINBALL", title: "Epic Pinball", dir: "GAMES/PINBALL", run: "PINBALL.EXE"}
      ]
    },
    %{
      id: "catabyss",
      title: "The Catacomb Abyss (shareware)",
      kind: :shareware,
      owner: "Softdisk Publishing (Gamer's Edge)",
      licence: "Softdisk shareware license",
      texts: [],
      grant:
        "This program may be freely distributed over BBS systems as long as there are no files " <>
          "added to or removed from the original compressed file package.",
      terms: "https://www.classicdosgames.com/files/games/softdisk/catabs13.zip",
      downloads: [
        %{
          file: "catabs13.zip",
          url: "https://www.classicdosgames.com/files/games/softdisk/catabs13.zip",
          sha256: "c8232342d7d2f3a13ffa921198cc0723d11f80a7d5409aa29989a3ccb0182878",
          unpack: {:zip, [{"", "GAMES/CATABYSS/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/CATABYSS/LICENSE.DOC"],
      sources: [],
      commands: [
        %{name: "CATABYSS", title: "The Catacomb Abyss", dir: "GAMES/CATABYSS", run: "START.EXE"}
      ]
    },
    %{
      id: "lure",
      title: "Lure of the Temptress",
      kind: :freeware,
      owner: "Revolution Software",
      licence: "freeware (the ScummVM project's release, with the owner's license)",
      texts: [],
      grant:
        "You may distribute this game for free on any medium, provided this license and all " <>
          "associated copyright notices and disclaimers are left intact.",
      terms: "https://downloads.scummvm.org/frs/extras/Lure%20of%20the%20Temptress/lure-1.1.zip",
      downloads: [
        %{
          file: "lure-1.1.zip",
          url:
            "https://downloads.scummvm.org/frs/extras/Lure%20of%20the%20Temptress/lure-1.1.zip",
          sha256: "f3178245a1483da1168c3a11e70b65d33c389f1f5df63d4f3a356886c1890108",
          unpack: {:zip, [{"lure/", "GAMES/LURE/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/LURE/LICENSE.txt"],
      sources: [],
      commands: [
        %{name: "LURE", title: "Lure of the Temptress", dir: "GAMES/LURE", run: "LURE.EXE"}
      ]
    },
    %{
      id: "omf",
      title: "One Must Fall 2097",
      kind: :freeware,
      owner: "Diversions Entertainment",
      licence: "freeware since February 1999",
      texts: [],
      grant:
        "One Must Fall 2097 has been classified 'Freeware'. You can get it from some of the sites " <>
          "listed in our cool links section.",
      terms: "http://web.archive.org/web/20000226140651/http://www.omf.com:80/html/faq.html",
      downloads: [
        %{
          file: "omf21cd.zip",
          url: "https://www.classicdosgames.com/files/games/diversions/omf21cd.zip",
          sha256: "567bee1b6a71477da6777a8dbdd32bd78833bcdd88242e3df0579c38db889dff",
          unpack: {:zip, [{"", "GAMES/OMF/"}]}
        },
        # The game itself is a self-extracting archive inside the release; it
        # stays as released, and its files are laid in GAME beside it.
        %{
          file: "omf21cd.zip",
          url: "https://www.classicdosgames.com/files/games/diversions/omf21cd.zip",
          sha256: "567bee1b6a71477da6777a8dbdd32bd78833bcdd88242e3df0579c38db889dff",
          unpack: {:nested_zip, "OMF/OMF21.EXE", [{"", "GAMES/OMF/GAME/"}]}
        }
      ],
      exclude: [],
      licence_files: [],
      sources: [],
      commands: [
        %{name: "OMF", title: "One Must Fall 2097", dir: "GAMES/OMF/GAME", run: "OMF.EXE"}
      ]
    },
    %{
      id: "keen1",
      title: "Commander Keen: Marooned on Mars (episode 1)",
      kind: :shareware,
      owner: "id Software, licensed for distribution by Apogee Software",
      licence:
        "Apogee shareware (VENDOR.DOC): episode 1 only, at no charge, every file unmodified",
      texts: [],
      grant: @apogee_vendor,
      terms:
        "https://discmaster.textfiles.com/file/11878/2016.01.27.ftp.3drealms.com.tar.xz/2016.01.27.ftp.3drealms.com.tar/ftp.3drealms.com/share/1keen.zip",
      downloads: [
        %{
          file: "1keen.zip",
          url:
            "https://discmaster.textfiles.com/file/11878/2016.01.27.ftp.3drealms.com.tar.xz/2016.01.27.ftp.3drealms.com.tar/ftp.3drealms.com/share/1keen.zip",
          sha256: "c1b6c2ba73183a4e4fa049694a4da68628113229346fc6d0ed410d740d17791b",
          unpack: {:shr, "CK1SW131.SHR", [{"", "GAMES/KEEN1/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/KEEN1/VENDOR.DOC"],
      sources: [],
      commands: [
        %{name: "KEEN1", title: "Commander Keen 1", dir: "GAMES/KEEN1", run: "KEEN1.EXE"}
      ]
    },
    %{
      id: "keen4",
      title: "Commander Keen: Secret of the Oracle (episode 4)",
      kind: :shareware,
      owner: "id Software, licensed for distribution by Apogee Software",
      licence:
        "Apogee shareware (VENDOR.DOC): episode 1 only, at no charge, every file unmodified",
      texts: [],
      grant: @apogee_vendor,
      terms:
        "https://discmaster.textfiles.com/file/11878/2016.01.27.ftp.3drealms.com.tar.xz/2016.01.27.ftp.3drealms.com.tar/ftp.3drealms.com/share/4keen.zip",
      downloads: [
        %{
          file: "4keen.zip",
          url:
            "https://discmaster.textfiles.com/file/11878/2016.01.27.ftp.3drealms.com.tar.xz/2016.01.27.ftp.3drealms.com.tar/ftp.3drealms.com/share/4keen.zip",
          sha256: "f7c63feb8bbec817646d95aa26313df1654c01eda8f7ccc5cfd0c0bc0b5e305e",
          unpack: {:shr, "CK4SW14.SHR", [{"", "GAMES/KEEN4/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/KEEN4/VENDOR.DOC"],
      sources: [],
      commands: [
        %{name: "KEEN4", title: "Commander Keen 4", dir: "GAMES/KEEN4", run: "KEEN4E.EXE /NOEMS"}
      ]
    },
    %{
      id: "cosmo",
      title: "Cosmo's Cosmic Adventure (episode 1)",
      kind: :shareware,
      owner: "Apogee Software",
      licence:
        "Apogee shareware (VENDOR.DOC): episode 1 only, at no charge, every file unmodified",
      texts: [],
      grant: @apogee_vendor,
      terms: "https://www.classicdosgames.com/files/games/apogee/1cosmo.zip",
      downloads: [
        %{
          file: "1cosmo.zip",
          url: "https://www.classicdosgames.com/files/games/apogee/1cosmo.zip",
          sha256: "45e30c651e2676b818187d466a1135701b0b26145c7ad2f40775ed2d43acec4c",
          unpack: {:shr, "COSSW12.SHR", [{"", "GAMES/COSMO/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/COSMO/VENDOR.DOC"],
      sources: [],
      commands: [
        %{name: "COSMO", title: "Cosmo's Cosmic Adventure", dir: "GAMES/COSMO", run: "COSMO1.EXE"}
      ]
    },
    %{
      id: "crystal",
      title: "Crystal Caves (episode 1)",
      kind: :shareware,
      owner: "Apogee Software",
      licence:
        "Apogee shareware (VENDOR.DOC): episode 1 only, at no charge, every file unmodified",
      texts: [],
      grant: @apogee_vendor,
      terms: "https://www.classicdosgames.com/files/games/apogee/1cc10a.zip",
      downloads: [
        %{
          file: "1cc10a.zip",
          url: "https://www.classicdosgames.com/files/games/apogee/1cc10a.zip",
          sha256: "4cbf03e7965c4bbb7920821075e0c862667c7bbe35761bf08c395bbc0a5396b3",
          unpack: {:shr, "CCSW10A.SHR", [{"", "GAMES/CRYSTAL/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/CRYSTAL/VENDOR.DOC"],
      sources: [],
      commands: [%{name: "CRYSTAL", title: "Crystal Caves", dir: "GAMES/CRYSTAL", run: "CC1.EXE"}]
    },
    %{
      id: "secretag",
      title: "Secret Agent (episode 1)",
      kind: :shareware,
      owner: "Apogee Software",
      licence:
        "Apogee shareware (VENDOR.DOC): episode 1 only, at no charge, every file unmodified",
      texts: [],
      grant: @apogee_vendor,
      terms: "https://www.classicdosgames.com/files/games/apogee/1sa10a.zip",
      downloads: [
        %{
          file: "1sa10a.zip",
          url: "https://www.classicdosgames.com/files/games/apogee/1sa10a.zip",
          sha256: "d42ee4ac2023926fcf4fd7958d95fd48511fa3dd8f81cb83d360bc9de123aeec",
          unpack: {:shr, "SAMSW10A.SHR", [{"", "GAMES/SECRETAG/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/SECRETAG/VENDOR.DOC"],
      sources: [],
      commands: [
        %{name: "SECRETAG", title: "Secret Agent", dir: "GAMES/SECRETAG", run: "SAM1.EXE"}
      ]
    },
    %{
      id: "mbash",
      title: "Monster Bash (episode 1)",
      kind: :shareware,
      owner: "Apogee Software",
      licence:
        "Apogee shareware (VENDOR.DOC): episode 1 only, at no charge, every file unmodified",
      texts: [],
      grant: @apogee_vendor,
      terms: "https://www.classicdosgames.com/files/games/apogee/1bash21.zip",
      downloads: [
        %{
          file: "1bash21.zip",
          url: "https://www.classicdosgames.com/files/games/apogee/1bash21.zip",
          sha256: "172126a2c8403636390550f98ed8bfe73ce614f66f86745a1eaab85a9bef439b",
          # The newer installer's .SHR is a self-extracting zip.
          unpack: {:nested_zip, "MBSW21.SHR", [{"", "GAMES/MBASH/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/MBASH/VENDOR.DOC"],
      sources: [],
      commands: [%{name: "MBASH", title: "Monster Bash", dir: "GAMES/MBASH", run: "BASH1.EXE"}]
    },
    %{
      id: "duke2",
      title: "Duke Nukem II (shareware)",
      kind: :shareware,
      owner: "Apogee Software",
      licence:
        "Apogee shareware (VENDOR.DOC): episode 1 only, at no charge, every file unmodified",
      texts: [],
      grant: @apogee_vendor,
      terms: "https://www.classicdosgames.com/files/games/apogee/4duke.zip",
      downloads: [
        %{
          file: "4duke.zip",
          url: "https://www.classicdosgames.com/files/games/apogee/4duke.zip",
          sha256: "c94479ace93a8923615ddebea96bcd18242a3a31f54cdcbc84e02ca0ab685829",
          # The newer installer's .SHR is a self-extracting zip.
          unpack: {:nested_zip, "DN2SW10.SHR", [{"", "GAMES/DUKE2/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/DUKE2/VENDOR.DOC"],
      sources: [],
      commands: [%{name: "DUKE2", title: "Duke Nukem II", dir: "GAMES/DUKE2", run: "NUKEM2.EXE"}]
    },
    %{
      id: "hocus",
      title: "Hocus Pocus (shareware)",
      kind: :shareware,
      owner: "Moonlite Software, distributed by Apogee Software",
      licence:
        "Apogee shareware (VENDOR.DOC): episode 1 only, at no charge, every file unmodified",
      texts: [],
      grant: @apogee_vendor,
      terms: "https://www.classicdosgames.com/files/games/moonlite/1hp11.zip",
      downloads: [
        %{
          file: "1hp11.zip",
          url: "https://www.classicdosgames.com/files/games/moonlite/1hp11.zip",
          sha256: "83352f33279c05f8e6137c285e2432d0500cb07623a9d3875a17829ec7a342a4",
          # The newer installer's .SHR is a self-extracting zip.
          unpack: {:nested_zip, "HPSW11.SHR", [{"", "GAMES/HOCUS/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/HOCUS/VENDOR.DOC"],
      sources: [],
      # Its SETUP writes HOCUS.SAV (sound and controls), which the game needs.
      commands: [
        %{
          name: "HOCUS",
          title: "Hocus Pocus",
          dir: "GAMES/HOCUS",
          run: "IF NOT EXIST HOCUS.SAV SETUP.EXE\nHOCUS.EXE"
        }
      ]
    },
    %{
      id: "raptor",
      title: "Raptor: Call of the Shadows (shareware)",
      kind: :shareware,
      owner: "Cygnus Studios, distributed by Apogee Software",
      licence:
        "Apogee shareware (VENDOR.DOC): episode 1 only, at no charge, every file unmodified",
      texts: [],
      grant: @apogee_vendor,
      terms: "https://www.classicdosgames.com/files/games/mountainking/1rap12.zip",
      downloads: [
        %{
          file: "1rap12.zip",
          url: "https://www.classicdosgames.com/files/games/mountainking/1rap12.zip",
          sha256: "7d6b062dcdc76d9ea02d8d71af14e5043223581d792f6ead4eb1316fd0351552",
          # The newer installer's .SHR is a self-extracting zip.
          unpack: {:nested_zip, "RAPSW12.SHR", [{"", "GAMES/RAPTOR/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/RAPTOR/VENDOR.DOC"],
      sources: [],
      # Its SETUP writes SETUP.INI, which the game needs; its own DOS extender
      # page-faults on the resident CWSDPMI, unloaded for the game and loaded after.
      commands: [
        %{
          name: "RAPTOR",
          title: "Raptor",
          dir: "GAMES/RAPTOR",
          run: "IF NOT EXIST SETUP.INI SETUP.EXE\nCWSDPMI -u > NUL\nRAP.EXE",
          after: "CWSDPMI -p > NUL"
        }
      ]
    },
    %{
      id: "stryker",
      title: "Major Stryker (episode 1)",
      kind: :shareware,
      owner: "Apogee Software",
      licence: "Apogee shareware license (LICENSE.DOC): it rules only commercial distribution",
      texts: [],
      grant:
        "\"Commercially distribute\" means to distribute for money or other consideration. [...] It " <>
          "does *not* include distribution by any not-for-profit organization, by any hobby, user or " <>
          "computer interest group to its members, or electronically by any BBS.",
      terms: "https://www.classicdosgames.com/files/games/apogee/1majr14.zip",
      downloads: [
        %{
          file: "1majr14.zip",
          url: "https://www.classicdosgames.com/files/games/apogee/1majr14.zip",
          sha256: "031785559c7950bf00f19bc3958617ccd969348a47045d649d13647403616c00",
          # STRYKER.1 is the self-extracting zip its INSTALL.BAT unpacks with DEICE.
          unpack: {:nested_zip, "STRYKER.1", [{"", "GAMES/STRYKER/"}]}
        }
      ],
      exclude: [],
      licence_files: ["GAMES/STRYKER/LICENSE.DOC"],
      sources: [],
      commands: [
        %{name: "STRYKER", title: "Major Stryker", dir: "GAMES/STRYKER", run: "MAJOR.EXE"}
      ]
    }
  ]

  @doc """
  Titles that were checked and left off, with the reason — the record that
  keeps them from being tried again blind.
  """
  @spec excluded() :: %{String.t() => String.t()}
  def excluded do
    %{
      "cyberdogs" => @borland_pmode,
      "jazz" => @borland_pmode,
      "nippon" =>
        "needs 590 KB of free conventional memory; this PC leaves 565 KB (JEMM386 finds no upper " <>
          "memory to load the residents into)",
      "dreamweb" =>
        "needs EMS with a page frame (\"Unable to allocate Expanded Memory\"), which this PC's JEMM386 " <>
          "cannot set up without upper memory; the Arcade plays it through ScummVM",
      "wordresc" => @redwood_hang,
      "mathresc" => @redwood_hang,
      "duke1" =>
        "freezes on this PC at the first key, the picture standing still (also with held keys)",
      "paga" =>
        "stops while loading with \"Illegal function call in line 0 of module P1 TITB\", with the " <>
          "sound on or off",
      "biomenace" =>
        "stops at \"Initializing\" (the PC's EMS has no page frame) and, with /NOEMS, runs out of " <>
          "conventional memory (\"MM_GetPtr: Out of memory!\"; 565 KB free)",
      "carnage" =>
        "on this PC its title and demo loop on, the keyboard ignored (Enter and Esc, also held)",
      "jill" =>
        "stops at \"Detecting your hardware\" with every switch it offers (/SB, /NOSB, /NOSND); " <>
          "the only known fix is a third-party patch to the game, and its files stay as released"
    }
  end

  @spec all() :: [extra()]
  def all, do: @extras

  @spec get(String.t()) :: extra() | nil
  def get(id), do: Enum.find(@extras, &(&1.id == id))

  @doc """
  The folder on C: for a path inside an archive, by the first `layout` prefix
  it starts with: `{:copy, dest}`, `:skip` (a prefix mapped to `nil`, or a
  path `exclude` names), or a raise when no prefix maps it.
  """
  @spec place(String.t(), layout(), [Regex.t()]) :: {:copy, String.t()} | :skip
  def place(path, layout, exclude) do
    cond do
      Enum.any?(exclude, &Regex.match?(&1, path)) ->
        :skip

      true ->
        case Enum.find(layout, fn {prefix, _} -> String.starts_with?(path, prefix) end) do
          nil -> raise ArgumentError, "#{path}: no folder on C: is set for it"
          {_prefix, nil} -> :skip
          {prefix, dest} -> {:copy, dest_path(path, prefix, dest)}
        end
    end
  end

  # A prefix ending in "/" is a folder: the rest of the path goes under dest.
  # Otherwise the prefix is one file and dest is its full name on C:.
  defp dest_path(path, prefix, dest) do
    if prefix == "" or String.ends_with?(prefix, "/"),
      do: dest <> String.replace_prefix(path, prefix, ""),
      else: dest
  end

  @doc "The batch file a command becomes in `C:\\FDOS\\LINKS`: `{path on C:, text}`."
  @spec launcher(command()) :: {String.t(), String.t()}
  def launcher(%{name: name, dir: dir, run: run} = command) do
    args = " %1 %2 %3 %4 %5 %6 %7 %8 %9"
    after_run = if command[:after], do: command.after <> "\n", else: ""

    body =
      case dir do
        nil ->
          "@ECHO OFF\n#{run}#{args}\n#{after_run}"

        dir ->
          "@ECHO OFF\nC:\nCD \\#{String.replace(dir, "/", "\\")}\n#{run}#{args}\n#{after_run}CD \\\n"
      end

    {"FDOS/LINKS/#{name}.BAT", body}
  end

  @doc "The words the licence file uses for a title's terms."
  @spec kind_label(extra()) :: String.t()
  def kind_label(%{kind: :free}), do: "free software"
  def kind_label(%{kind: :no_charge}), do: "distributed at no charge"
  def kind_label(%{kind: :freeware}), do: "freeware"
  def kind_label(%{kind: :shareware}), do: "shareware"
end
