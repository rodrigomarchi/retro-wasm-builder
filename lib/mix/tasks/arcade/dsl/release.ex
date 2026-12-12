defmodule Mix.Tasks.Arcade.Dsl.Release do
  @moduledoc """
  The Damn Small Linux build the DSL PC boots, pinned by SHA-256: the
  project's own `dsl-4.11.rc2.iso`, the CD v86's own `dsl` profile boots,
  shipped exactly as published (its `.md5.txt` beside it lists the same
  file), and the kernel source the project publishes for it
  (`current/kernel/`: Linux 2.4.31, Knoppix's patch, DSL's configuration).

  The CD carries one closed module, Atheros's wireless HAL (`ath_hal.o`,
  HAL 0.9.17.2): its terms let anyone redistribute it unmodified with their
  disclaimer, which the licence file quotes. Everything else on the CD is
  free software; for the rest of its GPL sources the project makes a
  written offer (`GPL_Sources.txt`), passed along beside the PC.
  """

  @mirror "https://distro.ibiblio.org/damnsmall"
  @version "4.11 RC2"

  @iso %{
    name: "dsl-4.11.rc2.iso",
    url: "#{@mirror}/release_candidate/dsl-4.11.rc2.iso",
    # The project's dsl-4.11.rc2.iso.md5.txt: 4b61c7892eefc23b71d4931bdcc3f1f1.
    sha256: "e60d8205c2af82987eea1032dfbf36e511239c28a53278d83459146fae947306"
  }

  @sources [
    %{
      name: "linux-2.4.31.tar.gz",
      url: "#{@mirror}/current/kernel/linux-2.4.31.tar.gz",
      sha256: "6280d60504690a0c7a876e2b249538779ff21e8287cf2c03a89dcdf82a86001f",
      what: "Linux 2.4.31, the kernel DSL runs, as the project publishes it"
    },
    %{
      name: "knoppix-kernel.patch",
      url: "#{@mirror}/current/kernel/knoppix-kernel.patch",
      sha256: "007c5e8017c171cc3ab99366aa06dba88781742d836ce12de551e5ecff764f81",
      what: "Knoppix's kernel patch, which DSL applies"
    },
    %{
      name: "dsl.config",
      url: "#{@mirror}/current/kernel/dsl.config",
      sha256: "9a3f589306ade1ac07fbf3a122d31c93c8039a827b71bf905df892487a10b14b",
      what: "DSL's kernel configuration"
    },
    %{
      name: "GPL_Sources.txt",
      url: "#{@mirror}/GPL_Sources.txt",
      sha256: "57d4c5009500789745be908aba30eb5f72ea14324d81f84f622fa2d592b8849a",
      what: "The project's written offer of the CD's other GPL sources, passed along"
    }
  ]

  @spec version() :: String.t()
  def version, do: @version

  @doc "The CD, as the project publishes it."
  @spec iso() :: %{name: String.t(), url: String.t(), sha256: String.t()}
  def iso, do: @iso

  @doc "What ships in the PC's `source/` folder."
  @spec sources() :: [map()]
  def sources, do: @sources
end
