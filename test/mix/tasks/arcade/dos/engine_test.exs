defmodule Mix.Tasks.Arcade.Dos.EngineTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.{Engine, Seabios}

  @moduletag :tmp_dir

  describe "the v86 engine" do
    test "is npm's v86 0.5.494, pinned by its registry integrity" do
      assert Engine.version() == "0.5.494"
      assert Engine.tarball_url() == "https://registry.npmjs.org/v86/-/v86-0.5.494.tgz"
      assert "sha512-" <> b64 = Engine.integrity()
      assert byte_size(Base.decode64!(b64)) == 64
    end

    # libv86.js, not libv86.mjs: the static host serves .mjs as
    # application/octet-stream, which browsers refuse as a module.
    test "ships the script build, both WebAssembly builds and the licence" do
      assert Engine.files() == %{
               "package/build/libv86.js" => "libv86.js",
               "package/build/v86.wasm" => "v86.wasm",
               "package/build/v86-fallback.wasm" => "v86-fallback.wasm",
               "package/LICENSE" => "LICENSE.v86"
             }
    end

    test "a tarball is accepted only when its integrity matches", %{tmp_dir: dir} do
      path = Path.join(dir, "v86.tgz")
      File.write!(path, "tarball")
      good = "sha512-" <> Base.encode64(:crypto.hash(:sha512, "tarball"))

      assert :ok = Engine.verify_integrity!(path, good)

      error =
        assert_raise RuntimeError, fn ->
          Engine.verify_integrity!(path, "sha512-" <> Base.encode64(:binary.copy(<<0>>, 64)))
        end

      assert error.message =~ "integrity"
    end
  end

  describe "SeaBIOS" do
    test "is built by us from the release v86 uses, with v86's own configuration" do
      assert Seabios.release() == "rel-1.16.2"
      assert Seabios.commit() =~ ~r/\A[0-9a-f]{40}\z/
      assert Seabios.config_url() =~ "copy/v86/b8a39b11dd20/bios/seabios.config"
      assert Seabios.config_sha256() =~ ~r/\A[0-9a-f]{64}\z/
    end

    test "builds in an x86 Debian container pinned by digest, whatever the host" do
      assert Seabios.image() =~ ~r/\Adebian@sha256:[0-9a-f]{64}\z/
      assert ["--platform", "linux/amd64"] in chunks(Seabios.docker_args("/w"))
      assert Seabios.image() in Seabios.docker_args("/w")
    end

    defp chunks(args), do: Enum.chunk_every(args, 2, 1, :discard)

    test "the container checks out the pinned commit, builds, and archives that same source" do
      script = Seabios.build_script()

      assert script =~ ~r/git checkout (-q )?#{Seabios.commit()}/
      assert script =~ "cp /work/seabios.config .config"
      assert script =~ "make"
      assert script =~ "git archive"
      assert script =~ "out/bios.bin"
      assert script =~ "out/vgabios.bin"
    end
  end
end
