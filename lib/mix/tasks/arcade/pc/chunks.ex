defmodule Mix.Tasks.Arcade.Pc.Chunks do
  @moduledoc """
  The hard disk image as v86 fetches it from a static host: fixed-size parts,
  each compressed with zstd, named `hda-<first byte>-<byte after last>.img.zst`
  (v86's `use_parts` with `fixed_chunk_size`). The browser downloads only the
  parts the guest system reads.

  The parts live in a folder named by the image's hash: a new build is a new
  folder, so a session that is still running can never read parts of two
  different builds.
  """

  @doc "The file name v86 requests for the part starting at `start`."
  @spec part_name(non_neg_integer(), pos_integer()) :: String.t()
  def part_name(start, chunk_size), do: "hda-#{start}-#{start + chunk_size}.img.zst"

  @doc "The folder for an image with this SHA-256."
  @spec dir_name(String.t()) :: String.t()
  def dir_name(sha256), do: "disk-" <> binary_part(sha256, 0, 8)

  @doc "Write `image` as compressed parts of `chunk_size` bytes into `out_dir`."
  @spec split!(String.t(), String.t(), pos_integer()) :: %{
          size: non_neg_integer(),
          parts: non_neg_integer()
        }
  def split!(image, out_dir, chunk_size) do
    size = File.stat!(image).size

    if rem(size, chunk_size) != 0 do
      raise ArgumentError,
            "#{image} (#{size} bytes) is not a whole number of #{chunk_size}-byte parts"
    end

    File.mkdir_p!(out_dir)

    parts =
      image
      |> File.stream!(chunk_size)
      |> Stream.with_index()
      |> Enum.reduce(0, fn {bytes, index}, count ->
        name = part_name(index * chunk_size, chunk_size)
        File.write!(Path.join(out_dir, name), :zstd.compress(bytes))
        count + 1
      end)

    %{size: size, parts: parts}
  end
end
