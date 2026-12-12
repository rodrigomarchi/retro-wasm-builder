defmodule Mix.Tasks.Arcade.Kolibrios.ReleaseTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildKolibrios
  alias Mix.Tasks.Arcade.Kolibrios.Release

  test "the floppy and the source are the same commit, pinned by SHA-256" do
    short = String.slice(Release.commit(), 0, 7)

    assert Release.image_7z_url() =~ "builds.kolibrios.org/en_US/"
    assert Release.image_7z_url() =~ "#{Release.version()}-#{short}-img.7z"
    assert Release.source_url() =~ Release.commit()
    assert Release.source_name() == "kolibrios-#{short}-src.tar.gz"

    for sha <- [Release.image_7z_sha256(), Release.image_sha256(), Release.source_sha256()],
        do: assert(sha =~ ~r/\A[0-9a-f]{64}\z/)
  end

  test "the licence file names the build, its hashes, the commit and every file taken out" do
    text = File.read!("priv/licenses/games/kolibrios.txt")

    assert text =~ "KolibriOS #{Release.version()}"
    assert text =~ Release.image_7z_sha256()
    assert text =~ Release.image_sha256()
    assert text =~ Release.source_sha256()
    assert text =~ Release.commit()

    for path <- Mix.Tasks.Arcade.Kolibrios.Floppy.removed(),
        do: assert(text =~ path, "#{path} is not named in the licence file")
  end

  test "the floppy is named by its hash, so caches never mix builds" do
    assert BuildKolibrios.floppy_name(String.duplicate("ab", 32)) == "kolibri-abababab.img"
  end
end
