defmodule Mix.Tasks.Arcade.Dos.LicensesTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.Licenses

  describe "recognising a standard licence in a package's own file" do
    test "the GNU licences, by their own headings" do
      assert Licenses.standard_text("GNU GENERAL PUBLIC LICENSE\n Version 2, June 1991\n") ==
               "GPL-2.0.txt"

      assert Licenses.standard_text("   GNU GENERAL PUBLIC LICENSE\n Version 3, 29 June 2007") ==
               "GPL-3.0.txt"

      assert Licenses.standard_text("GNU LIBRARY GENERAL PUBLIC LICENSE\nVersion 2, June 1991") ==
               "LGPL-2.0.txt"

      assert Licenses.standard_text(
               "GNU LESSER GENERAL PUBLIC LICENSE\nVersion 2.1, February 1999"
             ) ==
               "LGPL-2.1.txt"

      assert Licenses.standard_text("GNU LESSER GENERAL PUBLIC LICENSE\nVersion 3, 29 June 2007") ==
               "LGPL-3.0.txt"

      assert Licenses.standard_text(
               "GNU Free Documentation License\nVersion 1.3, 3 November 2008"
             ) ==
               "GFDL-1.3.txt"

      assert Licenses.standard_text("GNU AFFERO GENERAL PUBLIC LICENSE\nVersion 3") ==
               "AGPL-3.0.txt"
    end

    test "anything else is quoted as it is" do
      assert Licenses.standard_text("Copyright (c) 2023 Someone\n\nPermission is hereby granted") ==
               nil
    end
  end

  describe "a package's Copying-Policy, when it brings no licence file" do
    test "names the full text that goes with it" do
      assert Licenses.policy_texts("GNU General Public License, Version 2") ==
               {:texts, ["GPL-2.0.txt"]}

      assert Licenses.policy_texts("GNU General Public License, version 2.0") ==
               {:texts, ["GPL-2.0.txt"]}

      assert Licenses.policy_texts("GNU General Public License, Version 3") ==
               {:texts, ["GPL-3.0.txt"]}

      assert Licenses.policy_texts("GNU General Public License, v3") == {:texts, ["GPL-3.0.txt"]}

      assert Licenses.policy_texts("GNU General Public License, Version 1") ==
               {:texts, ["GPL-1.0.txt"]}

      assert Licenses.policy_texts("GNU General Public License, Version 2 & 3") ==
               {:texts, ["GPL-2.0.txt", "GPL-3.0.txt"]}

      assert Licenses.policy_texts("GNU GPL") == {:texts, ["GPL-2.0.txt"]}

      assert Licenses.policy_texts("GNU Library General Public License, Version 2") ==
               {:texts, ["LGPL-2.0.txt"]}

      assert Licenses.policy_texts("GNU Free Documentation License, Version 1.1") ==
               {:texts, ["GFDL-1.1.txt"]}

      assert Licenses.policy_texts("Artistic License") == {:texts, ["Artistic-1.0.txt"]}
    end

    test "public domain needs no text" do
      assert Licenses.policy_texts("Public Domain") == :public_domain
      assert Licenses.policy_texts("Unlicense (Public Domain)") == :public_domain
    end

    test "permissive licences carry their notice in the source that ships beside" do
      assert Licenses.policy_texts("MIT License") == :notice_in_source
      assert Licenses.policy_texts("Simplified (2-Clause) BSD License") == :notice_in_source
      assert Licenses.policy_texts("BSD 3-Clause License") == :notice_in_source
    end

    test "a policy it cannot place is an error, not a guess" do
      assert Licenses.policy_texts("Freeware, see documentation") == :unknown
    end
  end

  describe "reading a package's LSM" do
    test "takes the maintainer when the author is blank" do
      meta =
        Licenses.parse_lsm(
          "Title: X\nVersion: 1\nAuthor:\nMaintained-by: Jim Hall\nCopying-Policy: MIT\n"
        )

      assert meta.author == "Jim Hall"
    end
  end

  describe "the generated part" do
    test "says where the source archives are, in full" do
      assert Licenses.intro() =~ "https://static.retrohexchat.app/arcade/freedos/source/"
    end
  end

  describe "a package's block in the licence file" do
    @meta %{
      id: "grafx2",
      version: "2.2",
      title: "GrafX2",
      author: "Sunset Design",
      policy: "GNU General Public License, Version 2",
      group: "apps"
    }

    test "says what the package is, its policy verbatim and where its source is" do
      block = Licenses.package_block(@meta, [], ["grafx2.zip"])

      assert block =~ "grafx2 2.2 — GrafX2"
      assert block =~ "Author: Sunset Design"
      assert block =~ "Copying-Policy (from the package): GNU General Public License, Version 2"
      assert block =~ "Full text: GPL-2.0.txt, beside this file."
      assert block =~ "Source: grafx2.zip"
    end

    test "quotes a licence file that is not a standard text, and points to a standard one" do
      own = [{"DOC/GRAFX2/LICENSE", "Copyright (c) Sunset Design\nPermission granted."}]
      block = Licenses.package_block(@meta, own, ["grafx2.zip"])

      assert block =~ "--- DOC/GRAFX2/LICENSE (from the package) ---"
      assert block =~ "Permission granted."

      gpl = [{"COPYING", "GNU GENERAL PUBLIC LICENSE\nVersion 2, June 1991\n..."}]
      block = Licenses.package_block(@meta, gpl, ["grafx2.zip"])

      assert block =~ "COPYING (from the package): GPL-2.0.txt, beside this file."
      refute block =~ "Version 2, June 1991"
    end

    test "names the full text its policy asks for even when it quotes a file of its own" do
      own = [{"SOURCE/JEMM/TOOLS/LICENSE.TXT", "a sub-tool's terms"}]
      block = Licenses.package_block(%{@meta | policy: "Artistic License"}, own, ["jemm.zip"])

      assert block =~ "Full text: Artistic-1.0.txt, beside this file."
      assert block =~ "a sub-tool's terms"
    end

    test "Vim's licence file, UGANDA.TXT, counts as a licence file" do
      assert Licenses.licence_file?("EDIT/VIM/DOC/UGANDA.TXT")
      assert Licenses.licence_file?("DOC/X/COPYING")
      refute Licenses.licence_file?("DOC/X/README.TXT")
    end

    test "says so when the package names no author" do
      assert Licenses.package_block(%{@meta | author: ""}, [], ["grafx2.zip"]) =~
               "Author: not stated in the package"
    end

    test "names every source archive when the package's source is DJGPP's" do
      block = Licenses.package_block(%{@meta | id: "dj_gcc"}, [], ["gcc471s.zip"])

      assert block =~ "Source: gcc471s.zip"
    end

    test "fails when the package has no licence text and a policy it cannot place" do
      assert_raise RuntimeError, ~r/grafx2/, fn ->
        Licenses.package_block(%{@meta | policy: "Freeware"}, [], ["grafx2.zip"])
      end
    end
  end
end
