defmodule Mix.Tasks.Arcade.Dos.Seabios do
  @moduledoc """
  The PC's BIOS and VGA BIOS, built here from SeaBIOS's source so that the
  source published beside the game is exactly the one the binaries came from
  (LGPL-3.0).

  It is the release v86 itself ships (`rel-1.16.2`, set by `copy/v86`'s
  `bios/fetch-and-build-seabios.sh`) with v86's own `bios/seabios.config`,
  pinned to the commit that introduced it. The build runs in a Debian
  container pinned by digest, so it needs only Docker on the build machine;
  the container also writes the source archive of that same commit.
  """

  @release "rel-1.16.2"
  @repo "https://github.com/coreboot/seabios"
  @commit "ea1b7a0733906b8425d948ae94fba63c32b1d425"
  @config_url "https://raw.githubusercontent.com/copy/v86/b8a39b11dd20/bios/seabios.config"
  @config_sha256 "0edc4229d66686e6262009db2dde7a612521f0c68c137c38baf2a1d8c539f96c"
  @image "debian@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e"

  @spec release() :: String.t()
  def release, do: @release

  @spec commit() :: String.t()
  def commit, do: @commit

  @spec config_url() :: String.t()
  def config_url, do: @config_url

  @spec config_sha256() :: String.t()
  def config_sha256, do: @config_sha256

  @spec image() :: String.t()
  def image, do: @image

  @doc "The shell script the container runs in `/work`."
  @spec build_script() :: String.t()
  def build_script do
    """
    set -eu
    apt-get update -qq
    apt-get install -y -qq --no-install-recommends build-essential python3 python-is-python3 git ca-certificates >/dev/null
    rm -rf seabios
    git clone -q #{@repo} seabios
    cd seabios
    git checkout -q #{@commit}
    cp /work/seabios.config .config
    make -s
    cp out/bios.bin /work/seabios.bin
    cp out/vgabios.bin /work/vgabios.bin
    git archive --format=tar.gz --prefix=seabios-#{@release}/ -o /work/seabios-#{@release}.tar.gz #{@commit}
    gcc --version | head -1 > /work/compiler.txt
    """
  end

  @doc "The `docker` arguments: an x86 container (SeaBIOS is built with `-m32`), even on an ARM host."
  @spec docker_args(String.t()) :: [String.t()]
  def docker_args(work_dir) do
    ["run", "--rm", "--platform", "linux/amd64", "-v", "#{work_dir}:/work", "-w", "/work"] ++
      [@image, "sh", "-c", build_script()]
  end

  @doc """
  Build `seabios.bin` and `vgabios.bin` into `work_dir` (skipped when both are
  there), with the source archive and v86's config beside them.
  """
  @spec build!(String.t()) :: :ok
  def build!(work_dir) do
    work_dir = Path.expand(work_dir)
    outputs = ["seabios.bin", "vgabios.bin", "seabios-#{@release}.tar.gz"]

    if Enum.all?(outputs, &File.regular?(Path.join(work_dir, &1))) do
      :ok
    else
      File.mkdir_p!(work_dir)

      Mix.Tasks.Arcade.Dos.Fetch.fetch!(
        @config_url,
        Path.join(work_dir, "seabios.config"),
        @config_sha256
      )

      case System.cmd("docker", docker_args(work_dir), stderr_to_stdout: true) do
        {_, 0} -> :ok
        {out, code} -> raise "SeaBIOS build failed (docker exit #{code}):\n#{out}"
      end
    end
  end
end
