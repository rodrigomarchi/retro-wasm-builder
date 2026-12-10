defmodule Mix.Tasks.Arcade.Dos.SourcesTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.{Packages, Sources}

  test "every source archive is pinned by SHA-256 and lives on DJGPP's archive" do
    for source <- Sources.all() do
      assert source.sha256 =~ ~r/\A[0-9a-f]{64}\z/, "#{source.id}: bad sha256"
      assert String.starts_with?(source.url, "https://www.delorie.com/pub/djgpp/"), source.id
      assert String.ends_with?(source.url, "/#{source.id}.zip"), source.id
    end
  end

  test "every source archive carries the proof that it matches the binary on the drive" do
    for source <- Sources.all() do
      %{binary_zip: zip, file: file, sha256: sha} = source.proof

      assert String.ends_with?(zip, ".zip"), source.id
      assert file != "", source.id
      assert sha =~ ~r/\A[0-9a-f]{64}\z/, "#{source.id}: bad proof hash"
    end
  end

  test "every source archive covers a package on the drive, and none is left over" do
    covered =
      for %{source: {:external, archives}} <- Packages.all(),
          archive <- archives,
          uniq: true,
          do: archive

    assert Enum.sort(covered) == Enum.sort(Sources.ids())
  end
end
