defmodule Mix.Tasks.Arcade.CompressTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Compress

  @moduletag :tmp_dir

  test "a compressible file gets a gzip copy that unpacks to the same bytes", %{tmp_dir: dir} do
    data = String.duplicate("E1M1 hangar ", 5_000)
    File.write!(Path.join(dir, "game.data"), data)

    assert {1, 0, 0} = Compress.compress_all(dir)
    gz = File.read!(Path.join(dir, "game.data.gz"))
    assert :zlib.gunzip(gz) == data
    assert byte_size(gz) < byte_size(data) / 3
  end

  test "images, audio, archives and tiny files are left alone", %{tmp_dir: dir} do
    big = String.duplicate("x", 10_000)
    for name <- ~w(shot.webp music.ogg bundle.zip), do: File.write!(Path.join(dir, name), big)
    File.write!(Path.join(dir, "tiny.js"), "var a = 1;")

    assert {0, 0, 0} = Compress.compress_all(dir)
    assert Path.wildcard(Path.join(dir, "*.gz")) == []
  end

  test "the DOS disk's zstd parts get no gzip copy, which nginx would serve in their place", %{
    tmp_dir: dir
  } do
    File.write!(
      Path.join(dir, "hda-0-262144.img.zst"),
      :zstd.compress(:binary.copy(<<0>>, 262_144))
      |> IO.iodata_to_binary()
      |> String.duplicate(400)
    )

    assert {0, 0, 0} = Compress.compress_all(dir)
    assert Path.wildcard(Path.join(dir, "*.gz")) == []
  end

  test "a second run keeps fresh copies, and drops copies whose file is gone", %{tmp_dir: dir} do
    File.mkdir_p!(Path.join(dir, "licenses"))
    File.write!(Path.join(dir, "licenses/doom.txt"), String.duplicate("GPL ", 1_000))
    File.write!(Path.join(dir, "old.wasm.gz"), "stale")

    assert {1, 0, 1} = Compress.compress_all(dir)
    assert {0, 1, 0} = Compress.compress_all(dir)
    refute File.exists?(Path.join(dir, "old.wasm.gz"))
  end

  test "a published .tar.gz is an archive, never a stale copy to drop", %{tmp_dir: dir} do
    tarball = Path.join(dir, "seabios-rel-1.16.2.tar.gz")
    File.write!(tarball, :zlib.gzip(String.duplicate("source ", 1000)))

    Compress.compress_all(dir)

    assert File.exists?(tarball)
    refute File.exists?(tarball <> ".gz")
  end

  test "a file changed after its copy is compressed again", %{tmp_dir: dir} do
    path = Path.join(dir, "index.js")
    File.write!(path, String.duplicate("a", 5_000))
    Compress.compress_all(dir)

    File.write!(path, String.duplicate("b", 5_000))
    File.touch!(path, System.os_time(:second) + 5)

    assert {1, 0, 0} = Compress.compress_all(dir)
    assert :zlib.gunzip(File.read!(path <> ".gz")) == String.duplicate("b", 5_000)
  end
end
