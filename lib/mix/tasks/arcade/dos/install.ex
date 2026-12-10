defmodule Mix.Tasks.Arcade.Dos.Install do
  @moduledoc """
  The FreeDOS installer's rule for where each file of a package lands on C:,
  so the drive the build writes is the drive a FreeDOS install would have.

  - `BIN/`, `DOC/`, `HELP/`, `NLS/`, `CPI/` and `APPINFO/` go under the DOS
    directory, `C:\\FDOS` (`%DOSDIR%`).
  - Any other folder (`GAMES/`, `DEVEL/`, `APPS/`, `EDIT/`, `UTIL/`, `GUI/`, …)
    is the program's own and goes to the root of the drive.
  - `BATLINKS/X.BAT` is a ready launcher and joins the others in
    `C:\\FDOS\\LINKS`, which is on the `PATH`.
  - `LINKS/X.BAT` holds only the path of the program to start; the installer
    writes a launcher for it in `C:\\FDOS\\LINKS`, and so does this module.
  - `SOURCE/` stays off the drive: the package's zip ships beside the game.

  FAT does not tell case apart, so two packages writing the same path in
  different case write the same file. The same bytes twice are fine; different
  bytes fail the build rather than let one package silently overwrite another.
  """

  @dos_dir "FDOS"
  @system_folders ~w(BIN DOC HELP NLS CPI APPINFO)

  @type content :: binary() | {:file, String.t()}

  @doc "Where a file of a package goes, by its path inside the package zip."
  @spec target(String.t()) :: {:copy, String.t()} | {:link, String.t()} | :skip
  def target(path) do
    [folder | rest] = String.split(path, "/", parts: 2)

    case String.upcase(folder) do
      "SOURCE" -> :skip
      "LINKS" -> {:link, Path.join([@dos_dir, "LINKS" | rest])}
      "BATLINKS" -> {:copy, Path.join([@dos_dir, "LINKS" | rest])}
      upper when upper in @system_folders -> {:copy, Path.join(@dos_dir, path)}
      _ -> {:copy, path}
    end
  end

  @doc "The launcher a `LINKS/` file stands for: run the program it names with the arguments given."
  @spec launcher(binary()) :: binary()
  def launcher(link_text) do
    program =
      link_text
      |> String.trim()
      |> String.replace("/", "\\")
      |> String.trim_leading("\\")
      |> String.upcase()

    if program == "", do: raise(ArgumentError, "a LINKS file names no program")

    "@ECHO OFF\r\nC:\\#{program} %1 %2 %3 %4 %5 %6 %7 %8 %9\r\n"
  end

  @doc """
  Every file the drive gets, from each package's `{path in zip, content}` list,
  as `%{path on C: => {package, content}}`. A `LINKS/` file's content is read
  to write its launcher.
  """
  @spec plan([{String.t(), [{String.t(), content()}]}]) :: %{
          String.t() => {String.t(), content()}
        }
  def plan(packages) do
    {plan, _seen} =
      for {package, files} <- packages, {path, content} <- files, reduce: {%{}, %{}} do
        acc -> place(acc, package, target(path), content)
      end

    plan
  end

  defp place(acc, _package, :skip, _content), do: acc

  defp place(acc, package, {:link, dest}, content),
    do: place(acc, package, {:copy, dest}, launcher(read(content)))

  defp place({plan, seen}, package, {:copy, dest}, content) do
    key = String.upcase(dest)

    case seen do
      %{^key => first} ->
        {owner, existing} = plan[first]

        if read(existing) == read(content) do
          {plan, seen}
        else
          raise "#{dest}: packages #{owner} and #{package} both write it, with different bytes"
        end

      _ ->
        {Map.put(plan, dest, {package, content}), Map.put(seen, key, dest)}
    end
  end

  defp read({:file, path}), do: File.read!(path)
  defp read(binary) when is_binary(binary), do: binary
end
