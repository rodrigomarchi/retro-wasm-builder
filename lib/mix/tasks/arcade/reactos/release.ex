defmodule Mix.Tasks.Arcade.Reactos.Release do
  @moduledoc """
  The ReactOS release the ReactOS PC installs, pinned by SHA-256: the boot CD
  (the project's own GitHub release, a zip holding the ISO) and the source
  archive of the same release (the project's download page points at it on
  SourceForge), which ships beside the PC as the GPL asks.

  ReactOS is free software: "The code of ReactOS is licensed under GNU GPL
  2.0" (the project's README). The CD carries no Microsoft binaries.
  """

  @version "0.4.16"
  @iso_zip_url "https://github.com/reactos/reactos/releases/download/0.4.16-release/ReactOS-0.4.16-i386.zip"
  @iso_zip_sha256 "e5851510cf5b79ef51a76b8155dd5ef7faca1155f44d0a1d41c35b77ece4ce2a"
  @iso_name "ReactOS-0.4.16-i386.iso"
  @source_url "https://downloads.sourceforge.net/reactos/ReactOS-0.4.16-src.zip"
  @source_sha256 "86567149606bf0c2f9acd4d53234170f8ee3da9cd22a7d276202cfa74657e8c3"
  # The commit the source archive was cut from (the zip's own comment).
  @commit "822e8647792a2c43f033e3e00ed273d59f163c7b"

  @spec version() :: String.t()
  def version, do: @version

  @spec iso_zip_url() :: String.t()
  def iso_zip_url, do: @iso_zip_url

  @spec iso_zip_sha256() :: String.t()
  def iso_zip_sha256, do: @iso_zip_sha256

  @doc "The ISO's name inside the zip."
  @spec iso_name() :: String.t()
  def iso_name, do: @iso_name

  @spec source_url() :: String.t()
  def source_url, do: @source_url

  @spec source_sha256() :: String.t()
  def source_sha256, do: @source_sha256

  @doc "The name the source archive ships under, beside the PC."
  @spec source_name() :: String.t()
  def source_name, do: "ReactOS-#{@version}-src.zip"

  @spec commit() :: String.t()
  def commit, do: @commit
end
