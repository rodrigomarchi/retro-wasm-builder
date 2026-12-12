defmodule Mix.Tasks.Arcade.Dsl.ReleaseTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildDsl
  alias Mix.Tasks.Arcade.Dsl.Release

  test "the CD and every source are the project's own, pinned by SHA-256" do
    for file <- [Release.iso() | Release.sources()] do
      assert file.url =~ "https://distro.ibiblio.org/damnsmall/"
      assert Path.basename(file.url) == file.name
      assert file.sha256 =~ ~r/\A[0-9a-f]{64}\z/
    end
  end

  test "the kernel source, its patch, its configuration and the GPL offer ship" do
    names = Enum.map(Release.sources(), & &1.name)
    assert names == ~w(linux-2.4.31.tar.gz knoppix-kernel.patch dsl.config GPL_Sources.txt)
  end

  test "the licence file names the CD, its hash, the GPL offer and the Atheros terms" do
    text = File.read!("priv/licenses/games/dsl.txt")

    assert text =~ "DAMN SMALL LINUX #{String.upcase(Release.version())}"
    assert text =~ Release.iso().sha256
    assert text =~ "byte for byte"
    assert text =~ "We honnor the GPL"
    assert text =~ "ath_hal.o"
    assert text =~ "The materials contained herein are unmodified"
    assert text =~ "NO WARRANTY"
  end

  test "the CD is named by its hash, so caches never mix builds" do
    assert BuildDsl.cd_name(String.duplicate("ab", 32)) == "dsl-abababab.iso"
  end
end
