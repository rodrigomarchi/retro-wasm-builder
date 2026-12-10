defmodule Mix.Tasks.Arcade.Dos.ChunksTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.Chunks

  @moduletag :tmp_dir

  test "a part is named as v86 asks for it: base, first byte, byte after the last, extension" do
    assert Chunks.part_name(0, 65_536) == "hda-0-65536.img.zst"
    assert Chunks.part_name(131_072, 65_536) == "hda-131072-196608.img.zst"
  end

  test "the folder is named by the image's hash, so a new build is a new folder" do
    assert Chunks.dir_name(String.duplicate("ab", 32)) == "disk-abababab"
  end

  test "splitting covers the image with no gap, each part unpacking to its bytes", %{
    tmp_dir: dir
  } do
    image = Path.join(dir, "hda.img")
    bytes = for i <- 0..(4 * 1024 - 1), into: <<>>, do: <<rem(i * 7, 256)>>
    File.write!(image, bytes)

    out = Path.join(dir, "parts")
    assert %{size: 4096, parts: 4} = Chunks.split!(image, out, 1024)

    for start <- [0, 1024, 2048, 3072] do
      [part] = :zstd.decompress(File.read!(Path.join(out, Chunks.part_name(start, 1024))))
      assert part == binary_part(bytes, start, 1024)
    end

    assert length(File.ls!(out)) == 4
  end

  test "an image that is not a whole number of parts is refused", %{tmp_dir: dir} do
    image = Path.join(dir, "hda.img")
    File.write!(image, :binary.copy(<<0>>, 1500))

    assert_raise ArgumentError, fn -> Chunks.split!(image, Path.join(dir, "p"), 1024) end
  end

  test "an empty part, most of a fresh drive, costs almost nothing", %{tmp_dir: dir} do
    image = Path.join(dir, "hda.img")
    File.write!(image, :binary.copy(<<0>>, 262_144))

    Chunks.split!(image, Path.join(dir, "p"), 262_144)

    assert File.stat!(Path.join([dir, "p", Chunks.part_name(0, 262_144)])).size < 100
  end
end
