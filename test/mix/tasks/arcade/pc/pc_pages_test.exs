defmodule Mix.Tasks.Arcade.PcPagesTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.{
    BuildAtarist,
    BuildDsl,
    BuildKolibrios,
    BuildPdp11,
    BuildReactos,
    BuildRiscos,
    PcPages,
    TouchPad
  }

  @machine %{
    disk: %{url: "disk-ec6f5a23/hda.img.zst", size: 1_073_741_824, chunk_size: 262_144},
    state: "state-ec6f5a23-v86-0.5.494.bin.zst",
    version: "0.4.16",
    memory_mb: 512,
    vga_memory_mb: 8,
    acpi: true,
    uart1: true
  }

  @tag :tmp_dir
  test "writes the page the build writes, from the machine.json beside it", %{tmp_dir: dir} do
    File.write!(Path.join(dir, "machine.json"), JSON.encode!(@machine))
    File.write!(Path.join(dir, "index.html"), "an older page")

    assert PcPages.write(dir, "reactos") == :ok
    assert File.read!(Path.join(dir, "index.html")) == BuildReactos.page(@machine)
  end

  @tag :tmp_dir
  test "writes RISC OS's page too, with the folders its machine.json lists", %{tmp_dir: dir} do
    machine = %{version: "5.30", empty_dirs: ["!Boot/Choices", "Public"]}
    File.write!(Path.join(dir, "machine.json"), JSON.encode!(machine))

    assert PcPages.write(dir, "riscos") == :ok
    assert File.read!(Path.join(dir, "index.html")) == BuildRiscos.page(machine)
  end

  @tag :tmp_dir
  test "writes the Atari ST's page with its phone pad, which the build adds", %{tmp_dir: dir} do
    machine = %{emutos: "1.4", disks: [%{id: "nova", name: "Nova Defense", url: "nova-1.st"}]}
    File.write!(Path.join(dir, "machine.json"), JSON.encode!(machine))

    assert PcPages.write(dir, "atarist") == :ok
    page = File.read!(Path.join(dir, "index.html"))
    assert page == TouchPad.inject(BuildAtarist.page(machine), "atarist", TouchPad.version())
    assert File.regular?(Path.join(dir, "touchpad.js"))
  end

  @tag :tmp_dir
  test "writes the PDP-11's page, its System list and boot answers whole", %{tmp_dir: dir} do
    File.write!(Path.join(dir, "machine.json"), JSON.encode!(pdp11()))

    assert PcPages.write(dir, "pdp11") == :ok
    assert File.read!(Path.join(dir, "index.html")) =~ BuildPdp11.page(pdp11())
  end

  # A PDP-11 is a minicomputer, not a PC: a viewer said so. Each page speaks of
  # its machine by name; only the DOS Prompt's is "the PC".
  test "each page calls its machine by its name, never the PC" do
    floppy = %{disk: %{url: "k.img", size: 1}, acpi: false, memory_mb: 128, vga_memory_mb: 8}

    pages = [
      {"the PDP-11", BuildPdp11.page(pdp11())},
      {"the Atari ST", BuildAtarist.page(%{emutos: "1.4", disks: []})},
      {"RISC OS", BuildRiscos.page(%{version: "5.30", empty_dirs: []})},
      {"ReactOS", BuildReactos.page(@machine)},
      {"KolibriOS", BuildKolibrios.page(Map.put(floppy, :version, "0.7.7"))},
      {"Damn Small Linux", BuildDsl.page(Map.put(floppy, :version, "4.11 RC2"))}
    ]

    for {name, page} <- pages do
      assert page =~ "Starting #{name}…"
      assert page =~ ~s(title="Restart #{name}")
      refute visible(page) =~ ~r/\b[Tt]he PC\b/
    end
  end

  defp pdp11 do
    %{
      disks: [%{id: "v5", name: "Unix V5", boot: [["Boot> ", "boot rk0\r"]]}],
      scripts: ["bootcode.js", "pdp11.js"]
    }
  end

  # What a reader sees: neither the comments nor the code around the texts.
  defp visible(page) do
    page
    |> String.replace(~r/<!--.*?-->/s, "")
    |> String.replace(~r/\/\*.*?\*\//s, "")
    |> String.replace(~r/^\s*\/\/.*$/m, "")
  end

  @tag :tmp_dir
  test "leaves a PC that was not built alone", %{tmp_dir: dir} do
    assert PcPages.write(dir, "dsl") == :not_built
    refute File.exists?(Path.join(dir, "index.html"))
  end
end
