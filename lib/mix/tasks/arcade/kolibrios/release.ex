defmodule Mix.Tasks.Arcade.Kolibrios.Release do
  @moduledoc """
  The KolibriOS build the KolibriOS PC boots, pinned by SHA-256: the
  project's own English floppy image (`builds.kolibrios.org/en_US`, a 7z
  holding `kolibri.img`, the image v86's own `kolibrios` profile boots) and
  the source of the same commit, from the project's official GitHub mirror of
  git.kolibrios.org, which ships beside the PC as the GPL asks.

  KolibriOS is free software: its repository's `COPYING.TXT` is the GNU
  General Public License, version 2.

  The project publishes automatic builds and keeps only the latest one
  online: the build caches the 7z, and a newer build is a new pin here.
  """

  @version "0.7.7.0+8930"
  @commit "d50642ce1fd19283f7b0fe592467b66b40c83039"
  @image_7z_url "https://builds.kolibrios.org/en_US/kolibrios-0.7.7.0+8930-d50642c-img.7z"
  # The project's own sha256sums.txt beside the build lists the same hash.
  @image_7z_sha256 "d90f8fdb574f3ab6be98f899f96244433bf0e1ff071c58736d4e55fa1aa73f54"
  @image_name "kolibri.img"
  @image_sha256 "3ff24874235e2c4d39ba7cd7fb7a2ceb32a45923c0604ec17a8505c0a3a04cc2"
  @source_url "https://codeload.github.com/KolibriOS/kolibrios/tar.gz/#{@commit}"
  @source_sha256 "115d6e6e8b70dcd59fc8781a1cf52739082a97fb6c12cca335cd4ddcfdf8b1ca"

  @spec version() :: String.t()
  def version, do: @version

  @doc "The git commit the image was built from (its boot screen shows it)."
  @spec commit() :: String.t()
  def commit, do: @commit

  @spec image_7z_url() :: String.t()
  def image_7z_url, do: @image_7z_url

  @spec image_7z_sha256() :: String.t()
  def image_7z_sha256, do: @image_7z_sha256

  @doc "The floppy image's name inside the 7z."
  @spec image_name() :: String.t()
  def image_name, do: @image_name

  @doc "The floppy image's own SHA-256, checked after it is unpacked."
  @spec image_sha256() :: String.t()
  def image_sha256, do: @image_sha256

  @spec source_url() :: String.t()
  def source_url, do: @source_url

  @spec source_sha256() :: String.t()
  def source_sha256, do: @source_sha256

  @doc "The name the source archive ships under, beside the PC."
  @spec source_name() :: String.t()
  def source_name, do: "kolibrios-#{String.slice(@commit, 0, 7)}-src.tar.gz"
end
