defmodule Mix.Tasks.Arcade.Dos.TestDisk do
  @shortdoc "Write the DOS PC's test disk (D:) for a script under test/dos/runtests"

  @moduledoc """
  A small FAT16 hard disk that the boot check mounts as the PC's second disk,
  D:. `FDAUTO.BAT` ends with `IF EXIST D:\\RUNTEST.BAT CALL D:\\RUNTEST.BAT`, so a
  script on it runs once the PC is up; it writes its results to COM1, which the
  check reads, and this module appends `ECHO RHC-DONE > COM1` so the check knows
  it finished. The disk never ships: the PC users get has no D:.

  Files the script needs (sources to compile, inputs) live in a folder beside
  it named after it, and are copied to the root of D:.

      mix arcade.dos.test_disk test/dos/runtests/system.bat tmp/dos/test.img
  """

  use Mix.Task

  alias Mix.Tasks.Arcade.Dos.Image

  @no_boot_code :binary.copy(<<0>>, 512)

  @impl true
  def run([script, image]), do: build!(script, image)
  def run(_), do: Mix.raise("usage: mix arcade.dos.test_disk SCRIPT.bat IMAGE")

  @doc "Write the test disk for `script` to `image`."
  @spec build!(String.t(), String.t()) :: :ok
  def build!(script, image) do
    body = script |> File.read!() |> String.trim_trailing()
    runtest = Image.dos_lines(body <> "\nECHO RHC-DONE > COM1\n")
    fixtures_dir = Path.rootname(script)

    fixtures =
      if File.dir?(fixtures_dir) do
        for name <- File.ls!(fixtures_dir),
            into: %{},
            do: {name, {:file, Path.join(fixtures_dir, name)}}
      else
        %{}
      end

    Image.build!(Map.put(fixtures, "RUNTEST.BAT", runtest), %{mbr: @no_boot_code}, image,
      fat: 16,
      size_mib: 16
    )
  end
end
