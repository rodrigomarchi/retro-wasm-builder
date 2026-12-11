defmodule Mix.Tasks.Arcade.Dos.ShrTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.Shr

  # zlib's contrib/blast test: these bytes explode to "AIAIAIAIAIAIA".
  @blast_example <<0x00, 0x04, 0x82, 0x24, 0x25, 0x8F, 0x80, 0x7F>>

  test "explode decodes PKWARE DCL implode data, copies that overlap included" do
    assert Shr.explode(@blast_example) == "AIAIAIAIAIAIA"
  end

  test "explode refuses what is not an implode stream" do
    assert_raise ArgumentError, ~r/not a PKWARE DCL/, fn -> Shr.explode("PK\x03\x04") end
    assert_raise ArgumentError, ~r/ends early/, fn -> Shr.explode(<<0, 4, 0x82>>) end
  end

  test "files reads each entry's name, size and data" do
    entry = fn name, data ->
      padded = name <> :binary.copy(<<0>>, 16 - byte_size(name))

      padded <>
        :binary.copy(<<0>>, 0x88 - 16) <>
        <<byte_size(data)::little-32>> <>
        :binary.copy(<<0>>, 0x1C) <> data
    end

    archive =
      :binary.copy(<<0>>, 0x3A) <>
        entry.("A.TXT", @blast_example) <> entry.("B.TXT", @blast_example)

    assert Shr.files(archive) == [{"A.TXT", "AIAIAIAIAIAIA"}, {"B.TXT", "AIAIAIAIAIAIA"}]
  end

  test "an archive cut inside an entry fails" do
    assert_raise ArgumentError, ~r/ends inside an entry/, fn ->
      Shr.files(:binary.copy(<<0>>, 0x3A) <> "A.TXT")
    end
  end
end
