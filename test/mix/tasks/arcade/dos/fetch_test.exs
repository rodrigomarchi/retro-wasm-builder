defmodule Mix.Tasks.Arcade.Dos.FetchTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.Fetch

  @moduletag :tmp_dir

  defp zip!(dir, name, entries) do
    path = Path.join(dir, name)
    {:ok, _} = :zip.create(String.to_charlist(path), for({n, b} <- entries, do: {~c"#{n}", b}))
    path
  end

  defp sha(path), do: :crypto.hash(:sha256, File.read!(path)) |> Base.encode16(case: :lower)

  test "a download whose checksum matches is kept, and a second fetch does not download", %{
    tmp_dir: dir
  } do
    origin = Path.join(dir, "origin.zip")
    File.write!(origin, "FreeDOS")
    dest = Path.join(dir, "cache/kernel.zip")

    assert :ok = Fetch.fetch!("file://" <> origin, dest, sha(origin))
    assert File.read!(dest) == "FreeDOS"

    File.rm!(origin)
    assert :ok = Fetch.fetch!("file://" <> origin, dest, sha(dest))
  end

  test "a wrong checksum fails naming both hashes and leaves no file behind", %{tmp_dir: dir} do
    origin = Path.join(dir, "origin.zip")
    File.write!(origin, "tampered")
    dest = Path.join(dir, "kernel.zip")
    expected = String.duplicate("0", 64)

    error = assert_raise RuntimeError, fn -> Fetch.fetch!("file://" <> origin, dest, expected) end

    assert error.message =~ expected
    assert error.message =~ sha(origin)
    refute File.exists?(dest)
  end

  test "extraction writes every file but the package's SOURCE/ tree", %{tmp_dir: dir} do
    zip =
      zip!(dir, "grafx2.zip", [
        {"APPINFO/GRAFX2.LSM", "Begin3"},
        {"APPS/GRAFX2/BIN/GRAFX2.EXE", "MZ"},
        {"LINKS/GRAFX2.BAT", "apps\\grafx2\\bin\\grafx2.exe"},
        {"SOURCE/GRAFX2/SOURCES.ZIP", "PK"}
      ])

    out = Path.join(dir, "out")
    files = Fetch.extract!(zip, out)

    assert Enum.sort(files) ==
             ~w(APPINFO/GRAFX2.LSM APPS/GRAFX2/BIN/GRAFX2.EXE LINKS/GRAFX2.BAT)

    assert File.read!(Path.join(out, "APPS/GRAFX2/BIN/GRAFX2.EXE")) == "MZ"
    refute File.exists?(Path.join(out, "SOURCE"))
  end

  test "a zip says whether it carries its own source", %{tmp_dir: dir} do
    with_source = zip!(dir, "a.zip", [{"BIN/A.EXE", "MZ"}, {"SOURCE/A/SOURCES.ZIP", "PK"}])
    without = zip!(dir, "b.zip", [{"DEVEL/DJGPP/BIN/GCC.EXE", "MZ"}])

    assert Fetch.has_source?(with_source)
    refute Fetch.has_source?(without)
  end
end
