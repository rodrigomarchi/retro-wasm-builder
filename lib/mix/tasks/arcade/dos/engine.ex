defmodule Mix.Tasks.Arcade.Dos.Engine do
  @moduledoc """
  The v86 x86 emulator, from npm: the package `v86` is published by the
  `copy/v86` project's own CI (GitHub Actions, trusted publisher), pinned here
  by version and by the registry's SHA-512 integrity — as the Xash3D engine is
  taken from npm. Compiling v86 from source would need Rust, an LLVM with the
  wasm32 target and Java (Closure Compiler), none of them part of this build.

  The page loads `libv86.js` as a classic script (the static host serves
  `.mjs` as `application/octet-stream`, which browsers refuse as a module),
  which picks `v86.wasm` or, on a browser without the features it needs,
  `v86-fallback.wasm`.
  """

  @version "0.5.494"
  # The npm package records no commit; the project's CI published it from this
  # one (its run on 2026-11-27 23:38 UTC, the package at 23:58).
  @commit "3d290f2fcdde31e41a70374fc87fc6ba19bc6849"
  @integrity "sha512-ADC7I/RMC7u/FSgYv8d68I3DkL2+drxalZsjMXKqJ/XIbM62KvHvk4mFAjavloQSH0svkFY72EUzg5RM34BQug=="
  @files %{
    "package/build/libv86.js" => "libv86.js",
    "package/build/v86.wasm" => "v86.wasm",
    "package/build/v86-fallback.wasm" => "v86-fallback.wasm",
    "package/LICENSE" => "LICENSE.v86"
  }

  @spec version() :: String.t()
  def version, do: @version

  @spec commit() :: String.t()
  def commit, do: @commit

  @spec integrity() :: String.t()
  def integrity, do: @integrity

  @spec tarball_url() :: String.t()
  def tarball_url, do: "https://registry.npmjs.org/v86/-/v86-#{@version}.tgz"

  @doc "Files taken from the tarball, by path inside it → name beside the page."
  @spec files() :: %{String.t() => String.t()}
  def files, do: @files

  @doc "Download (cached) and verify the tarball, then copy the engine files into `dest_dir`."
  @spec install!(String.t(), String.t()) :: :ok
  def install!(cache_dir, dest_dir) do
    tarball = Path.join(cache_dir, "v86-#{@version}.tgz")

    unless File.regular?(tarball) and integrity_ok?(tarball, @integrity) do
      File.mkdir_p!(cache_dir)
      download!(tarball_url(), tarball)
    end

    verify_integrity!(tarball, @integrity)
    File.mkdir_p!(dest_dir)

    {:ok, entries} =
      :erl_tar.extract(String.to_charlist(tarball), [
        :compressed,
        :memory,
        files: Enum.map(Map.keys(@files), &String.to_charlist/1)
      ])

    for {name, bytes} <- entries do
      File.write!(Path.join(dest_dir, Map.fetch!(@files, List.to_string(name))), bytes)
    end

    if length(entries) != map_size(@files), do: raise("v86 tarball is missing engine files")
    :ok
  end

  @doc "Raise unless the file matches a `sha512-<base64>` integrity string."
  @spec verify_integrity!(String.t(), String.t()) :: :ok
  def verify_integrity!(path, integrity) do
    if integrity_ok?(path, integrity),
      do: :ok,
      else: raise("v86 tarball integrity mismatch: #{path} is not #{integrity}")
  end

  defp integrity_ok?(path, "sha512-" <> b64) do
    :crypto.hash(:sha512, File.read!(path)) == Base.decode64!(b64)
  end

  defp download!(url, dest) do
    case System.cmd("curl", ["-fsSL", "-o", dest, "--retry", "3", url], stderr_to_stdout: true) do
      {_, 0} -> :ok
      {out, code} -> raise "Download failed (curl exit #{code}): #{url}\n#{out}"
    end
  end
end
