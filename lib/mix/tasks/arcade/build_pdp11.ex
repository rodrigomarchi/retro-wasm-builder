defmodule Mix.Tasks.Arcade.BuildPdp11 do
  @moduledoc """
  Builds the PDP-11 PC — Unix V5 and 2.11BSD on Paul Nankervis's PDP-11/70
  emulator in JavaScript — into `priv/static/arcade/pdp11/`:

  1. download the emulator's scripts at a commit of its author's repository,
     fzstd, and the two disks' `.zst`, each checked by SHA-256
     (`Pdp11.Release`), into `tmp/pdp11/`, and unpack the disks (checked
     again);
  2. copy the scripts unmodified beside the page and the disks into
     `media/`, where the emulator's loader reads them by byte range (its own
     `media/<unit>.dsk` names, which is why they are not renamed by hash);
  3. write the page (`Pc.Page`), the machine's settings and `source/`: the
     emulator's scripts, which are its source (the systems' sources are on
     their disks).

  The licence file is `mix arcade.licenses pdp11`
  (`priv/licenses/games/pdp11.txt` + the emulator's and fzstd's texts).
  """

  alias Mix.Tasks.Arcade.Dos.{Fetch, SourceIndex}
  alias Mix.Tasks.Arcade.Pc.Page
  alias Mix.Tasks.Arcade.Pdp11.Release

  @cache "tmp/pdp11"

  # How each system is booted and logged into, prompt by prompt, as the
  # emulator's README and example boots show.
  @boots %{
    "bsd211" => [["Boot> ", "boot rp1\r"]],
    "v5" => [["Boot> ", "boot rk0\r"], ["@", "unix\r"]]
  }

  @spec build(String.t()) :: :ok
  def build(arcade_dir) do
    check_prerequisites!(~w(curl zstd))
    game = Path.join(arcade_dir, "pdp11")
    File.mkdir_p!(@cache)

    IO.puts(
      "  Fetching the PDP-11 emulator (#{String.slice(Release.commit(), 0, 7)}) and its disks..."
    )

    File.rm_rf!(game)
    File.mkdir_p!(Path.join(game, "media"))

    for script <- Release.scripts() do
      cached = Path.join(@cache, script.name)
      Fetch.fetch!(script.url, cached, script.sha256)
      File.cp!(cached, Path.join(game, script.name))
    end

    fzstd = Path.join(@cache, "fzstd-#{Release.fzstd().version}.js")
    Fetch.fetch!(Release.fzstd().url, fzstd, Release.fzstd().sha256)
    File.cp!(fzstd, Path.join(game, "fzstd.js"))

    disks =
      for disk <- Release.disks() do
        File.cp!(unpack!(disk), Path.join([game, "media", disk.file]))
        %{id: disk.id, name: disk.name, boot: Map.fetch!(@boots, disk.id)}
      end

    machine = %{disks: disks, scripts: Enum.map(Release.scripts(), & &1.name) |> load_order()}
    File.write!(Path.join(game, "machine.json"), JSON.encode!(machine))
    File.write!(Path.join(game, "index.html"), page(machine))
    publish_sources!(Path.join(game, "source"))
    :ok
  end

  @doc "The page, with the systems and the scripts baked in."
  @spec page(map()) :: String.t()
  def page(machine), do: Page.render(:pdp11, machine)

  @doc "The order the emulator's own page loads its scripts in."
  @spec load_order([String.t()]) :: [String.t()]
  def load_order(names),
    do: Enum.filter(~w(bootcode.js vt52.js pdp11.js fpp.js iopage.js vt11.js), &(&1 in names))

  # The emulator is plain JavaScript: its scripts are its source, published
  # here with their hashes. The systems' sources are on their own disks.
  defp publish_sources!(dir) do
    File.mkdir_p!(dir)

    entries =
      for script <- Release.scripts() do
        File.cp!(Path.join(@cache, script.name), Path.join(dir, script.name))

        %{
          file: script.name,
          what:
            "Paul Nankervis's emulator, commit #{String.slice(Release.commit(), 0, 7)} of github.com/paulnank/pdp11-js",
          sha256: script.sha256
        }
      end

    File.write!(Path.join(dir, "index.html"), SourceIndex.html(entries))
  end

  defp unpack!(disk) do
    zst = Path.join(@cache, disk.file <> ".zst")
    Fetch.fetch!(disk.url, zst, disk.zst_sha256)
    raw = Path.join(@cache, disk.file)

    unless File.regular?(raw) and Fetch.sha256_file(raw) == disk.sha256 do
      {_, 0} = System.cmd("zstd", ["-dqf", zst, "-o", raw])
    end

    actual = Fetch.sha256_file(raw)
    if actual != disk.sha256, do: raise("#{raw}: SHA-256 #{actual}, expected #{disk.sha256}")
    raw
  end

  defp check_prerequisites!(tools) do
    missing = Enum.reject(tools, &System.find_executable/1)
    if missing != [], do: raise("PDP-11 build needs: #{Enum.join(missing, ", ")}")
  end
end
