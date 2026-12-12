defmodule Mix.Tasks.Arcade.Riscos.ReleaseTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.BuildRiscos
  alias Mix.Tasks.Arcade.Riscos.Release

  test "the ROM and the disc are RISC OS Open's same release, pinned by SHA-256" do
    assert Release.rom_zip_url() =~
             "riscosopen.org/zipfiles/platform/riscpc/IOMD-Soft.#{Release.riscos()}.zip"

    assert Release.harddisc_url() =~
             "riscosopen.org/zipfiles/platform/common/HardDisc4.#{Release.riscos()}.zip"

    for sha <- [Release.rom_zip_sha256(), Release.harddisc_sha256(), Release.rpcemu_sha256()],
        do: assert(sha =~ ~r/\A[0-9a-f]{64}\z/)
  end

  test "RPCEmu-WASM is built with the toolchain its README names, from a pinned commit" do
    assert Release.emsdk() == "3.1.25"
    assert Release.qt() =~ ~r/\A6\.5\./
    assert Release.rpcemu_url() =~ Release.rpcemu_commit()
  end

  test "Qt's sources of every module the emulator links ship beside it" do
    names = for {name, url, sha} <- Release.qt_sources(), do: {name, url, sha}

    for {module, _} <- [{"qtbase", 1}, {"qtmultimedia", 1}, {"qtsvg", 1}] do
      assert Enum.any?(names, fn {name, url, sha} ->
               name == "#{module}-everywhere-src-#{Release.qt()}.tar.xz" and
                 url =~ "download.qt.io" and sha =~ ~r/\A[0-9a-f]{64}\z/
             end),
             module
    end
  end

  test "the licence file names the release, its hashes and every file left out" do
    text = File.read!("priv/licenses/games/riscos.txt")

    assert text =~ "RISC OS #{Release.riscos()}"
    assert text =~ Release.rom_zip_sha256()
    assert text =~ Release.harddisc_sha256()

    for {path, _reason} <- Release.excluded() do
      shown = Regex.replace(~r/,[0-9a-f]{3}$/, path, "")
      assert text =~ shown, "#{shown} is not named in the licence file"
    end
  end

  test "the engine texts name the commit and the versions built" do
    assert File.read!("priv/licenses/engines/rpcemu.txt") =~ Release.rpcemu_commit()
    qt = File.read!("priv/licenses/engines/qt.txt")
    assert qt =~ "Qt #{Release.qt()}"
    for {_name, _url, sha} <- Release.qt_sources(), do: assert(qt =~ sha)
  end

  test "the emulator's sound is switched on in its configuration" do
    assert BuildRiscos.sound_on("mem_size=32\nsound_enabled=0\nvram_size=2\n") ==
             "mem_size=32\nsound_enabled=1\nvram_size=2\n"
  end
end
