defmodule Mix.Tasks.Arcade.Compress do
  @shortdoc "Write a gzip copy beside each arcade file worth compressing"

  @moduledoc """
  Makes the games download faster without changing a byte the engines read.

  Beside every file that shrinks (`game.data`, `index.wasm`, `index.js`, the
  licence texts, ScummVM's data files), it writes `<file>.gz`. The static
  server sends that copy to browsers that accept gzip (`gzip_static on` in
  `../retro_hex_chat_infra`), and the browser unpacks it before the page sees
  it. A game's data shrinks to about a third: from far away, where the bytes
  come slowly, the wait shrinks with it.

  Files already compressed (images, audio, video, archives) are skipped, and so
  are CD and disk images, which v86 and the PDP-11 read by byte range (a range of a gzip copy would
  be the wrong bytes), and so is anything under 1 KB. A copy newer than its file is kept; a copy whose
  file is gone is deleted. `mix arcade.build` runs it last; run it alone over
  a built tree:

      mix arcade.compress
  """

  use Mix.Task

  @arcade_dir "priv/static/arcade"
  @min_size 1024
  # Formats that are compressed already: gzip only makes them bigger. A tar
  # is never copied either: `x.tar.gz` is a published source archive, not our
  # copy of a `x.tar`, and must not be taken for a stale one.
  @skip ~w(.gz .br .zst .zip .7z .tar .png .jpg .jpeg .gif .webp .ogg .mp3 .flac .mp4 .webm .bik .smk .avi .iso .dsk)

  @impl true
  def run(_args) do
    {written, kept, removed} = compress_all(Path.expand(@arcade_dir))
    IO.puts("  gzip copies: #{written} written, #{kept} up to date, #{removed} stale removed")
  end

  @doc "Brings every `.gz` copy under `dir` up to date; returns `{written, kept, removed}`."
  @spec compress_all(String.t()) :: {non_neg_integer(), non_neg_integer(), non_neg_integer()}
  def compress_all(dir) do
    files =
      Path.wildcard(Path.join(dir, "**/*"), match_dot: false) |> Enum.filter(&File.regular?/1)

    removed =
      for gz <- files,
          Path.extname(gz) == ".gz",
          root = Path.rootname(gz),
          Path.extname(root) not in @skip,
          not File.exists?(root) do
        File.rm!(gz)
      end

    {written, kept} =
      files
      |> Enum.filter(&worth_compressing?/1)
      |> Enum.reduce({0, 0}, fn file, {written, kept} ->
        if fresh?(file), do: {written, kept + 1}, else: {write_gzip(file) + written, kept}
      end)

    {written, kept, length(removed)}
  end

  @doc "Whether `path` is a file the server should also offer gzipped."
  @spec worth_compressing?(String.t()) :: boolean()
  def worth_compressing?(path) do
    String.downcase(Path.extname(path)) not in @skip and File.stat!(path).size >= @min_size
  end

  defp fresh?(file) do
    gz = file <> ".gz"

    File.exists?(gz) and
      File.stat!(gz, time: :posix).mtime >= File.stat!(file, time: :posix).mtime
  end

  # A copy that does not shrink the file is not written: the server then sends
  # the file itself.
  defp write_gzip(file) do
    data = File.read!(file)
    gz = gzip(data)

    if byte_size(gz) < byte_size(data) do
      File.write!(file <> ".gz", gz)
      1
    else
      File.rm(file <> ".gz")
      0
    end
  end

  @doc "`data` gzipped at the best compression: written once, downloaded many times."
  @spec gzip(binary()) :: binary()
  def gzip(data) do
    z = :zlib.open()

    try do
      # Window bits 31 = a 32 KB window with a gzip header and trailer.
      :ok = :zlib.deflateInit(z, 9, :deflated, 31, 9, :default)
      IO.iodata_to_binary([:zlib.deflate(z, data), :zlib.deflate(z, [], :finish)])
    after
      :zlib.close(z)
    end
  end
end
