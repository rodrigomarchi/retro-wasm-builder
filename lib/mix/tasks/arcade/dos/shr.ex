defmodule Mix.Tasks.Arcade.Dos.Shr do
  @moduledoc """
  The files inside an Apogee shareware installer's `.SHR` archive — what its
  `INSTALL.EXE` writes to the disk, which Apogee's own VENDOR.DOC names as the
  version for distribution.

  The archive is a 0x3A-byte header, then one entry per file: its name (16
  bytes, NUL-padded) at the entry's start, its compressed size (32-bit
  little-endian) at 0x88, its data at 0xA8. The data is PKWARE's Data
  Compression Library "implode" format, decoded here (`explode/1`) after
  Mark Adler's `blast.c` (zlib's contrib), whose tables this follows.
  """

  import Bitwise

  @header 0x3A
  @name_bytes 16
  @size_at 0x88
  @data_at 0xA8

  @doc "Every file in a `.SHR` archive: `[{name, contents}]`, in the archive's order."
  @spec files(binary()) :: [{String.t(), binary()}]
  def files(archive) when byte_size(archive) > @header do
    archive |> binary_part(@header, byte_size(archive) - @header) |> entries([])
  end

  defp entries(<<>>, acc), do: Enum.reverse(acc)

  defp entries(rest, acc) when byte_size(rest) >= @data_at do
    <<name::binary-size(@name_bytes), _::binary>> = rest
    <<_::binary-size(@size_at), size::little-32, _::binary>> = rest
    name = name |> :binary.split(<<0>>) |> hd()

    unless name =~ ~r/\A[[:print:]]+\z/,
      do: raise(ArgumentError, "SHR entry with an unreadable name: #{inspect(name)}")

    <<_::binary-size(@data_at), data::binary-size(^size), next::binary>> = rest
    entries(next, [{name, explode(data)} | acc])
  end

  defp entries(rest, _acc),
    do: raise(ArgumentError, "SHR archive ends inside an entry (#{byte_size(rest)} bytes left)")

  # blast.c's code descriptions: each byte is a code length (low nibble) and how
  # many symbols in a row have it, less one (high nibble).
  @litlen [
            11,
            124,
            8,
            7,
            28,
            7,
            188,
            13,
            76,
            4,
            10,
            8,
            12,
            10,
            12,
            10,
            8,
            23,
            8,
            9,
            7,
            6,
            7,
            8,
            7
          ] ++
            [6, 55, 8, 23, 24, 12, 11, 7, 9, 11, 12, 6, 7, 22, 5, 7, 24, 6, 11, 9, 6, 7, 22, 7] ++
            [11, 38, 7, 9, 8, 25, 11, 8, 11, 9, 12, 8, 12, 5, 38, 5, 38, 5, 11, 7, 5, 6, 21, 6] ++
            [10, 53, 8, 7, 24, 10, 27, 44, 253, 253, 253, 252, 252, 252, 13, 12, 45, 12, 45, 12] ++
            [61, 12, 45, 44, 173]
  @lenlen [2, 35, 36, 53, 38, 23]
  @distlen [2, 20, 53, 230, 247, 151, 248]
  @base {3, 2, 4, 5, 6, 7, 8, 9, 10, 12, 16, 24, 40, 72, 136, 264}
  @extra {0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8}

  @doc """
  Decode PKWARE DCL "implode" data. Raises on a stream that is not one (an
  unknown header, a code no table has, a distance before the start).
  """
  @spec explode(binary()) :: binary()
  def explode(<<lit, dict, _::binary>> = data) when lit in [0, 1] and dict in [4, 5, 6] do
    tables = %{lit: huffman(@litlen), len: huffman(@lenlen), dist: huffman(@distlen)}
    run(data, 16, lit == 1, dict, tables, <<>>)
  end

  def explode(_), do: raise(ArgumentError, "not a PKWARE DCL implode stream")

  defp run(data, pos, coded?, dict, tables, out) do
    {flag, pos} = bits(data, pos, 1)

    if flag == 1 do
      {symbol, pos} = decode(data, pos, tables.len)
      {more, pos} = bits(data, pos, elem(@extra, symbol))
      len = elem(@base, symbol) + more

      if len == 519 do
        out
      else
        shift = if len == 2, do: 2, else: dict
        {symbol, pos} = decode(data, pos, tables.dist)
        {low, pos} = bits(data, pos, shift)
        dist = (symbol <<< shift) + low + 1
        if dist > byte_size(out), do: raise(ArgumentError, "distance #{dist} before the start")
        run(data, pos, coded?, dict, tables, copy(out, dist, len))
      end
    else
      {byte, pos} = if coded?, do: decode(data, pos, tables.lit), else: bits(data, pos, 8)
      run(data, pos, coded?, dict, tables, <<out::binary, byte>>)
    end
  end

  # Bytes copied one at a time: a copy may overlap what it is writing.
  defp copy(out, _dist, 0), do: out

  defp copy(out, dist, len),
    do: copy(<<out::binary, :binary.at(out, byte_size(out) - dist)>>, dist, len - 1)

  # `n` bits, least significant first, from bit `pos` of `data`.
  defp bits(_data, pos, 0), do: {0, pos}

  defp bits(data, pos, n) do
    value =
      Enum.reduce((n - 1)..0//-1, 0, fn i, acc -> acc <<< 1 ||| bit(data, pos + i) end)

    {value, pos + n}
  end

  defp bit(data, pos) do
    index = pos >>> 3
    if index >= byte_size(data), do: raise(ArgumentError, "implode stream ends early")
    :binary.at(data, index) >>> (pos &&& 7) &&& 1
  end

  # A canonical Huffman code from its lengths: counts per length and the
  # symbols ordered by length, then by value.
  defp huffman(rep) do
    lengths = Enum.flat_map(rep, fn byte -> List.duplicate(byte &&& 15, (byte >>> 4) + 1) end)
    counts = for len <- 1..13, do: Enum.count(lengths, &(&1 == len))

    symbols =
      lengths
      |> Enum.with_index()
      |> Enum.reject(fn {len, _} -> len == 0 end)
      |> Enum.sort_by(fn {len, symbol} -> {len, symbol} end)
      |> Enum.map(&elem(&1, 1))
      |> List.to_tuple()

    %{counts: counts, symbols: symbols}
  end

  # blast.c reads the code bits inverted.
  defp decode(data, pos, %{counts: counts, symbols: symbols}),
    do: decode(data, pos, counts, symbols, 0, 0, 0)

  defp decode(_data, _pos, [], _symbols, _code, _first, _index),
    do: raise(ArgumentError, "no code of that length in the table")

  defp decode(data, pos, [count | counts], symbols, code, first, index) do
    code = code ||| bxor(bit(data, pos), 1)

    if code < first + count do
      {elem(symbols, index + code - first), pos + 1}
    else
      decode(data, pos + 1, counts, symbols, code <<< 1, (first + count) <<< 1, index + count)
    end
  end
end
