defmodule Mix.Tasks.Arcade.PcPages do
  @shortdoc "Write the PCs' pages again over an already-built tree"

  @moduledoc """
  Writes again the page (`index.html`) of every built PC whose page is drawn
  from its `machine.json` alone — ReactOS, KolibriOS, Damn Small Linux, RISC OS,
  the PDP-11 and the Atari ST (with the phone pad its build adds, `arcade.touch_pad`) — so a change to the page template (`priv/pc/index.html.eex`, `Arcade.Pc.Page`)
  reaches the built tree without building the PCs again. Each page is the one
  its build would write from the same machine. Ends with `mix arcade.compress`:
  the static server sends a `.gz` even when it is older than its file.

      mix arcade.pc_pages               # every built one
      mix arcade.pc_pages reactos dsl   # only the named PCs
  """

  use Mix.Task

  alias Mix.Tasks.Arcade.{
    BuildAtarist,
    BuildDsl,
    BuildKolibrios,
    BuildPdp11,
    BuildReactos,
    BuildRiscos
  }

  alias Mix.Tasks.Arcade.TouchPad

  @arcade_dir "priv/static/arcade"
  @pages %{
    "reactos" => &BuildReactos.page/1,
    "kolibrios" => &BuildKolibrios.page/1,
    "dsl" => &BuildDsl.page/1,
    "riscos" => &BuildRiscos.page/1,
    "atarist" => &BuildAtarist.page/1,
    "pdp11" => &BuildPdp11.page/1
  }

  @impl Mix.Task
  def run(args) do
    names = if args == [], do: Map.keys(@pages), else: args

    for name <- names do
      unless Map.has_key?(@pages, name), do: Mix.raise("no PC page named #{name}")

      case write(Path.join(@arcade_dir, name), name) do
        :ok -> Mix.shell().info("  #{name}/index.html")
        :not_built -> Mix.shell().info("  #{name}: not built, skipped")
      end
    end

    Mix.Task.run("arcade.compress")
  end

  @doc """
  Write `dir/index.html` for the PC `name` from `dir/machine.json`;
  `:not_built` when the PC has no machine there.
  """
  @spec write(String.t(), String.t()) :: :ok | :not_built
  def write(dir, name) do
    machine_file = Path.join(dir, "machine.json")

    if File.regular?(machine_file) do
      machine = machine_file |> File.read!() |> JSON.decode!() |> atomize()
      File.write!(Path.join(dir, "index.html"), Map.fetch!(@pages, name).(machine))
      if Map.has_key?(TouchPad.profiles(), name), do: TouchPad.install(dir, name)
      :ok
    else
      :not_built
    end
  end

  # The builds hand the page atom-keyed maps; the file stores them as JSON.
  defp atomize(%{} = map), do: Map.new(map, fn {k, v} -> {String.to_atom(k), atomize(v)} end)
  defp atomize(list) when is_list(list), do: Enum.map(list, &atomize/1)
  defp atomize(value), do: value
end
