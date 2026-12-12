defmodule Mix.Tasks.Arcade.Riscos.Release do
  @moduledoc """
  What the RISC OS PC is built from, each pinned:

  - **RPCEmu-WASM** (GMH-Code's WebAssembly port of the RPCEmu Risc PC
    emulator, GPL-2 or later), at a commit, built as its README says: with
    Emscripten 3.1.25 and Qt 6.5 for WebAssembly (multi-threaded);
  - **Qt 6.5.3** for WebAssembly, fetched by aqtinstall; its modules are
    "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only", and the PC links them
    statically under the GPL, so their sources ship beside it;
  - **RISC OS 5.30** for the Risc PC from RISC OS Open's download pages: the
    IOMD ROM image (softload) and the HardDisc4 disc image, the same release;
  - **coi-serviceworker** (MIT), which gives the page the cross-origin
    isolation multi-threaded WebAssembly needs on a host that does not send
    the headers itself.
  """

  @rpcemu_commit "117988857e2f80cc1d089a3524784194f90a3a14"
  @rpcemu_sha256 "c5159106800224068cfa815c2d15ff8dc99eacc3815d900188d83c08df035803"
  @emsdk "3.1.25"
  @qt "6.5.3"
  @aqtinstall "3.3.0"
  # Qt's own source tarballs of the modules the PC links (download.qt.io).
  @qt_sources %{
    "qtbase" => "df2f4a230be4ea04f9798f2c19ab1413a3b8ec6a80bef359f50284235307b546",
    "qtmultimedia" => "ed64f3d2bb98c20cd12df19dbf84dc0233d9fcb2078fea812adf42eef9a0ff27",
    "qtsvg" => "fc41c47b69ca1f80473cd4b11996394155781105345392961d064d04f95d5bef"
  }

  @riscos "5.30"
  @rom_zip_url "https://www.riscosopen.org/zipfiles/platform/riscpc/IOMD-Soft.5.30.zip"
  @rom_zip_sha256 "69defdaa0429c0cb22432eb5df648cde51a73b1810cf77e6ccaded2418853dfa"
  @rom_in_zip "soft/!Boot/Resources/SoftLoad/riscos"
  @harddisc_url "https://www.riscosopen.org/zipfiles/platform/common/HardDisc4.5.30.zip"
  @harddisc_sha256 "2d0ae90df9412622950b05d1b95dbb07ed95c144213e7d677401a75c330c570e"

  # HardDisc4's files no licence lets us share, left off the PC's disc, each
  # with its reason (written in the licence file too).
  @excluded [
    {"Utilities/!ChangeFSI/hpcdtoppm,ff8",
     "Hadmut Danisch's hpcdtoppm (PhotoCD import), licensed for non-commercial use only"},
    {"Diversions/!Hopper",
     "its music is \"copyright their respective authors\" and its QTM player \"All rights reserved\", with no grant"},
    {"Utilities/!SparkFS", "carries no licence text"},
    {"Apps/!Omni", "its !Help says \"It is not Public Domain or Freeware\""}
  ]

  @coi_url "https://registry.npmjs.org/coi-serviceworker/-/coi-serviceworker-0.1.7.tgz"
  @coi_integrity "sha512-bjSUqEngCPOkErY2vbyWsaIGCNRODYzlNycaREVw5s12/C8SM+RnRUUeX6pZbTtov6C52ZLY/+tvHK+BDxuUuA=="

  @spec rpcemu_commit() :: String.t()
  def rpcemu_commit, do: @rpcemu_commit

  @spec rpcemu_url() :: String.t()
  def rpcemu_url, do: "https://codeload.github.com/GMH-Code/RPCEmu/tar.gz/#{@rpcemu_commit}"

  @spec rpcemu_sha256() :: String.t()
  def rpcemu_sha256, do: @rpcemu_sha256

  @doc "The name the RPCEmu source ships under, beside the PC."
  @spec rpcemu_source_name() :: String.t()
  def rpcemu_source_name, do: "RPCEmu-WASM-#{String.slice(@rpcemu_commit, 0, 7)}.tar.gz"

  @spec emsdk() :: String.t()
  def emsdk, do: @emsdk

  @spec qt() :: String.t()
  def qt, do: @qt

  @spec aqtinstall() :: String.t()
  def aqtinstall, do: @aqtinstall

  @doc "The Qt modules the PC links, each `{name, url, sha256}`: their sources ship beside it."
  @spec qt_sources() :: [{String.t(), String.t(), String.t()}]
  def qt_sources do
    for {module, sha256} <- Enum.sort(@qt_sources) do
      name = "#{module}-everywhere-src-#{@qt}.tar.xz"
      {name, "https://download.qt.io/archive/qt/6.5/#{@qt}/submodules/#{name}", sha256}
    end
  end

  @spec riscos() :: String.t()
  def riscos, do: @riscos

  @spec rom_zip_url() :: String.t()
  def rom_zip_url, do: @rom_zip_url

  @spec rom_zip_sha256() :: String.t()
  def rom_zip_sha256, do: @rom_zip_sha256

  @doc "The ROM image's path inside the softload zip."
  @spec rom_in_zip() :: String.t()
  def rom_in_zip, do: @rom_in_zip

  @spec harddisc_url() :: String.t()
  def harddisc_url, do: @harddisc_url

  @spec harddisc_sha256() :: String.t()
  def harddisc_sha256, do: @harddisc_sha256

  @doc "HardDisc4's files left off the disc, `{path, reason}` (paths as HostFS names them)."
  @spec excluded() :: [{String.t(), String.t()}]
  def excluded, do: @excluded

  @spec coi_url() :: String.t()
  def coi_url, do: @coi_url

  @doc "The npm registry's integrity of the coi-serviceworker tarball."
  @spec coi_integrity() :: String.t()
  def coi_integrity, do: @coi_integrity
end
