defmodule Mix.Tasks.Arcade.Pdp11.ReleaseTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildPdp11
  alias Mix.Tasks.Arcade.Pdp11.Release

  test "every script and disk comes from the author's repository at one commit, pinned" do
    for file <- Release.scripts() ++ Release.disks() do
      assert file.url =~ "raw.githubusercontent.com/paulnank/pdp11-js/#{Release.commit()}/"
    end

    for sha <-
          Enum.map(Release.scripts(), & &1.sha256) ++
            Enum.flat_map(Release.disks(), &[&1.zst_sha256, &1.sha256]) ++
            [Release.fzstd().sha256],
        do: assert(sha =~ ~r/\A[0-9a-f]{64}\z/)
  end

  # Only the systems whose owners' terms let anyone share them.
  test "ships Unix V5 and 2.11BSD only, never DEC's systems" do
    assert Enum.map(Release.disks(), & &1.file) == ~w(rp1.dsk rk0.dsk)
  end

  test "the page loads the scripts in the emulator's own order" do
    names = Enum.map(Release.scripts(), & &1.name)

    assert BuildPdp11.load_order(names) ==
             ~w(bootcode.js vt52.js pdp11.js fpp.js iopage.js vt11.js)
  end

  test "the licence texts quote the author's notice and say which files have none" do
    text = File.read!("priv/licenses/engines/pdp11_js.txt")
    assert text =~ Release.commit()
    assert text =~ "This code may be used freely"
    assert text =~ "carry no notice of their own"
    assert File.read!("priv/licenses/engines/fzstd.txt") =~ "MIT License"
  end
end
