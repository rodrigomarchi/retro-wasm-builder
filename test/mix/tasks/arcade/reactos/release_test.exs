defmodule Mix.Tasks.Arcade.Reactos.ReleaseTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildReactos
  alias Mix.Tasks.Arcade.Reactos.Release

  test "the CD and the source are the same release, pinned by SHA-256" do
    assert Release.iso_zip_url() =~ "/#{Release.version()}-release/"
    assert Release.source_url() =~ "ReactOS-#{Release.version()}-src.zip"
    assert Release.iso_zip_sha256() =~ ~r/\A[0-9a-f]{64}\z/
    assert Release.source_sha256() =~ ~r/\A[0-9a-f]{64}\z/
  end

  test "the licence file names the release, its CD's and source's hashes and commit" do
    text = File.read!("priv/licenses/games/reactos.txt")

    assert text =~ "ReactOS #{Release.version()}"
    assert text =~ Release.iso_zip_sha256()
    assert text =~ Release.source_sha256()
    assert text =~ Release.commit()
  end

  test "an install is keyed by everything that goes into it" do
    key = BuildReactos.install_key()

    assert key =~ ~r/\A[0-9a-f]{12}\z/
    assert key == BuildReactos.install_key()
  end
end
