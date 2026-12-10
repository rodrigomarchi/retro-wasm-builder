defmodule Mix.Tasks.Arcade.Dos.PackagesTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.{Packages, Sources}

  @groups ~w(apps archiver base boot devel disk drivers edit emulator games gui net sound tools unix util)
  @layers [:system, :unix, :editors, :apps, :games, :languages, :pascal, :djgpp]

  test "the C: drive carries 165 packages, each once" do
    ids = Packages.ids()

    assert length(ids) == 165
    assert ids == Enum.uniq(ids)
  end

  test "every package names its repository group, version, layer and the zip's SHA-256" do
    for package <- Packages.all() do
      assert package.group in @groups, "#{package.id}: unknown group #{inspect(package.group)}"
      assert package.layer in @layers, "#{package.id}: unknown layer #{inspect(package.layer)}"
      assert is_binary(package.version) and package.version != "", package.id
      assert package.sha256 =~ ~r/\A[0-9a-f]{64}\z/, "#{package.id}: bad sha256"
    end
  end

  test "no excluded package is on the drive" do
    excluded = Map.keys(Packages.excluded())

    assert excluded != []
    assert MapSet.disjoint?(MapSet.new(excluded), MapSet.new(Packages.ids()))
  end

  test "the non-free packages and the Arcade's own games are excluded with a reason" do
    excluded = Packages.excluded()

    for id <-
          ~w(unrar usbdos drmind kiloblas slowdown memteste lha cal tail psrinvad boom freedoom) do
      assert is_binary(excluded[id]) and excluded[id] != "", "#{id} has no reason"
    end
  end

  test "a package whose zip carries no source names the archives that do" do
    known = MapSet.new(Sources.ids())

    for %{source: {:external, archives}} = package <- Packages.all() do
      assert archives != [], package.id

      assert Enum.all?(archives, &MapSet.member?(known, &1)),
             "#{package.id}: #{inspect(archives)}"
    end
  end

  test "the DJGPP packages are the ones built from DJGPP's own source archives" do
    external = for %{source: {:external, _}} = p <- Packages.all(), do: p.id

    assert Enum.sort(external) ==
             ~w(dj_bin dj_faq dj_gcc dj_gdb dj_gpp dj_make dj_rhide dj_txinf djgpp)
  end

  test "a package's address is its zip in the FreeDOS 1.4 repository" do
    kernel = Enum.find(Packages.all(), &(&1.id == "kernel"))

    assert Packages.url(kernel) ==
             "https://www.ibiblio.org/pub/micro/pc-stuff/freedos/files/repositories/1.4/base/kernel.zip"
  end
end
