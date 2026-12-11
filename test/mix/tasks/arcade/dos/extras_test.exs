defmodule Mix.Tasks.Arcade.Dos.ExtrasTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildDos
  alias Mix.Tasks.Arcade.Dos.{Extras, Licenses}

  @kinds [:free, :freeware, :shareware, :no_charge]
  @texts "priv/licenses/texts"

  test "every classic program states its terms, owner and the quoted grant" do
    for extra <- Extras.all() do
      assert extra.kind in @kinds, "#{extra.id}: unknown kind"
      for field <- [:title, :owner, :licence, :grant], do: assert(extra[field] != "", extra.id)
      assert extra.terms =~ ~r{\Ahttps?://}, "#{extra.id}: terms must say where they are written"

      for text <- extra.texts,
          do: assert(File.exists?(Path.join(@texts, text)), "#{extra.id}: #{text} missing")
    end
  end

  test "ids are unique and every download is pinned" do
    ids = Enum.map(Extras.all(), & &1.id)
    assert ids == Enum.uniq(ids)

    for extra <- Extras.all(), download <- extra.downloads do
      assert download.sha256 =~ ~r/\A[0-9a-f]{64}\z/, "#{extra.id}/#{download.file}"
      assert download.url =~ ~r{\Ahttps?://}, "#{extra.id}/#{download.file}"
    end
  end

  test "commands are unique, fit DOS names and leave the existing ones alone" do
    names = for extra <- Extras.all(), c <- extra.commands, do: c.name
    taken = Enum.map(BuildDos.games(), &String.upcase(&1.id))
    taken = taken ++ Enum.map(BuildDos.launchers(), &elem(&1, 0))

    assert names == Enum.uniq(names)
    for name <- names, do: assert(name =~ ~r/\A[A-Z0-9]{1,8}\z/, name)
    assert MapSet.disjoint?(MapSet.new(names), MapSet.new(taken))
  end

  test "Epic's titles are never called freeware" do
    for extra <- Extras.all(), extra.owner =~ "Epic" do
      refute Extras.kind_label(extra) =~ ~r/freeware/i, extra.id
    end
  end

  describe "place/3" do
    @layout [
      {"readme.txt", "GAMES/KROZ/README.TXT"},
      {"1987 - Kingdom Of Kroz/", "GAMES/KROZ/KINGDOM/"},
      {"source/", nil}
    ]

    test "a folder prefix keeps the rest of the path; a file prefix names the file" do
      assert Extras.place("1987 - Kingdom Of Kroz/Kingdom.com", @layout, []) ==
               {:copy, "GAMES/KROZ/KINGDOM/Kingdom.com"}

      assert Extras.place("readme.txt", @layout, []) == {:copy, "GAMES/KROZ/README.TXT"}
    end

    test "a prefix mapped to nil and an excluded path stay off C:" do
      assert Extras.place("source/KROZ.PAS", @layout, []) == :skip

      assert Extras.place("1987 - Kingdom Of Kroz/TURBO.COM", @layout, [~r{TURBO\.COM$}]) ==
               :skip
    end

    test "a path no prefix maps fails rather than being guessed" do
      assert_raise ArgumentError, ~r/no folder on C:/, fn ->
        Extras.place("stray.txt", @layout, [])
      end
    end

    test "the empty prefix catches everything" do
      assert Extras.place("doc/faq", [{"", "GAMES/MORIA/"}], []) ==
               {:copy, "GAMES/MORIA/doc/faq"}
    end
  end

  test "a command enters its folder, runs and comes back; one without a folder just runs" do
    assert Extras.launcher(%{name: "ZZT", dir: "GAMES/ZZT", run: "ZZT.EXE"}) ==
             {"FDOS/LINKS/ZZT.BAT",
              "@ECHO OFF\nC:\nCD \\GAMES\\ZZT\nZZT.EXE %1 %2 %3 %4 %5 %6 %7 %8 %9\nCD \\\n"}

    assert Extras.launcher(%{name: "GWBASIC", dir: nil, run: "C:\\DEVEL\\GWBASIC\\GWBASIC.EXE"}) ==
             {"FDOS/LINKS/GWBASIC.BAT",
              "@ECHO OFF\nC:\\DEVEL\\GWBASIC\\GWBASIC.EXE %1 %2 %3 %4 %5 %6 %7 %8 %9\n"}
  end

  test "a command can put the PC back after the program" do
    {_, text} =
      Extras.launcher(%{name: "RAPTOR", dir: "GAMES/RAPTOR", run: "RAP.EXE", after: "CWSDPMI -p"})

    assert text =~ "RAP.EXE %1 %2 %3 %4 %5 %6 %7 %8 %9\nCWSDPMI -p\nCD \\\n"
  end

  describe "the licence block" do
    @extra %{
      id: "demo",
      title: "Demo",
      kind: :shareware,
      owner: "Apogee Software",
      licence: "Apogee shareware VENDOR.DOC",
      grant: "Everyone can copy it",
      terms: "https://example.org/vendor.doc",
      texts: ["GPL-2.0.txt"],
      licence_files: ["GAMES/DEMO/VENDOR.DOC"],
      commands: [%{name: "DEMO", dir: "GAMES/DEMO", run: "DEMO.EXE"}]
    }

    test "quotes the grant, says where it is written and prints the licence files" do
      block = Licenses.extra_block(@extra, %{"GAMES/DEMO/vendor.doc" => "Pass it on."}, ["s.zip"])

      assert block =~ "Demo — shareware"
      assert block =~ "Owner: Apogee Software"

      assert block =~
               ~s{Terms (quoted from https://example.org/vendor.doc):\n  "Everyone can copy it"}

      assert block =~ "Full text: GPL-2.0.txt, beside this file."
      assert block =~ "Source: s.zip"
      assert block =~ "--- C:\\GAMES\\DEMO\\VENDOR.DOC ---\nPass it on."
    end

    test "fails when a licence file is not on C:" do
      assert_raise RuntimeError, ~r/licence file/, fn -> Licenses.extra_block(@extra, %{}, []) end
    end
  end

  test "two writers of one path on C: fail the build, whatever the case" do
    assert BuildDos.merge_disjoint!(%{"A/B.TXT" => "1"}, %{"A/C.TXT" => "2"}) ==
             %{"A/B.TXT" => "1", "A/C.TXT" => "2"}

    assert_raise RuntimeError, ~r/written twice/, fn ->
      BuildDos.merge_disjoint!(%{"A/B.TXT" => "1"}, %{"a/b.txt" => "2"})
    end
  end
end
