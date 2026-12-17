defmodule Mix.Tasks.Arcade.Atarist.ReleaseTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Atarist.Release
  alias Mix.Tasks.Arcade.BuildAtarist

  test "EstyJS and EmuTOS are pinned by SHA-256" do
    assert Release.estyjs_url() =~ Release.estyjs_commit()
    assert Release.emutos_src_url() =~ "emutos-src-#{Release.emutos()}"

    for sha <- [Release.estyjs_sha256(), Release.emutos_src_sha256(), Release.rom_sha256()],
        do: assert(sha =~ ~r/\A[0-9a-f]{64}\z/)
  end

  test "every program is pinned and quotes its author's terms, with where they are" do
    for program <- Release.programs() do
      assert program.sha256 =~ ~r/\A[0-9a-f]{64}\z/, program.id
      {quote, where} = program.terms
      assert quote != "", program.id
      assert where =~ ~r{\Ahttps://}, program.id
    end
  end

  test "the licence file names every program, its download, hash and the author's words" do
    text = File.read!("priv/licenses/games/atarist.txt")
    assert text =~ "EmuTOS #{Release.emutos()}" or text =~ "EMUTOS #{Release.emutos()}"
    assert text =~ Release.rom_sha256()
    assert text =~ Release.emutos_src_sha256()

    for program <- Release.programs() do
      {quote, _} = program.terms
      assert text =~ program.sha256, program.id
      assert text =~ quote, program.id
    end
  end

  test "an AGPL program ships with its source" do
    for program <- Release.programs(),
        elem(program.terms, 0) =~ "AGPL",
        do: assert(program[:source], program.id)
  end

  test "the catalogue's disks are the release's programs" do
    %{"programs" => programs} = "priv/atarist/programs.json" |> File.read!() |> JSON.decode!()
    disks = for %{"disk" => disk} <- programs, disk != "", do: disk
    assert Enum.sort(disks) == Enum.sort(Enum.map(Release.programs(), & &1.id))
  end

  test "what does not run here stays out, each with its reason in the licence file" do
    text = File.read!("priv/licenses/games/atarist.txt")
    ids = Enum.map(Release.programs(), & &1.id)

    for %{name: name, reason: reason} = out <- Release.excluded() do
      refute out.id in ids, out.id
      assert text =~ name, name
      assert reason != "", name
    end

    # STOS Basic programs get no keyboard or joystick under EmuTOS
    # (EmuTOS's doc/incompatible.txt).
    assert Enum.any?(Release.excluded(), &(&1.id == "ballpark"))
    assert Enum.any?(Release.excluded(), &(&1.id == "squareoff"))
  end

  test "a program that reads the arrows as keys says so (EstyJS sends them to the joystick)" do
    rayoid = Enum.find(Release.programs(), &(&1.id == "rayoid"))
    assert rayoid.keys == :arrows
  end

  test "a disk is named by its program and its hash" do
    assert BuildAtarist.disk_name("nova", String.duplicate("ab", 32)) == "nova-abababab.st"
  end
end
