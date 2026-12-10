defmodule Mix.Tasks.Arcade.Dos.Install do
  @moduledoc """
  The FreeDOS installer's rule for where each file of a package lands on C:,
  so the drive the build writes is the drive a FreeDOS install would have:
  packages' own scripts look for their files there (PGME's `PGM.BAT` in
  `C:\\PGME`, OpenGEM in `C:\\OPENGEM`).

  The table is the one in the repository's own `fdnpkg.cfg` (FreeDOS 1.4):

  - `BIN/`, `DOC/`, `HELP/`, `NLS/`, `CPI/`, `APPINFO/` → `C:\\FDOS` (`%DOSDIR%`);
    `DRIVERS/` → `C:\\FDOS\\DRIVERS`.
  - `PROGS/`, `GUI/`, `ROOT/` → the root of C:.
  - `APPS/`, `EDIT/`, `SOUND/` → `C:\\APPS`; `ARCHIVER/`, `BOOT/`, `UNIX/`,
    `UTIL/` → `C:\\UTIL`; `DEVEL/`, `GAMES/`, `UTILS/`, `EMULATOR/` keep their
    name; `NET/`, `NETWORK/` → `C:\\NET`.
  - `BATLINKS/X.BAT` (and `BATLINK/`) is a ready launcher: `C:\\FDOS\\LINKS`.
  - `LINKS/X.BAT` holds only the path of the program to start; the installer
    writes a launcher for it in `C:\\FDOS\\LINKS`. Here the launcher is
    `X.COM`, our `priv/dos/LAUNCH.ASM` followed by the program's full path, so
    redirection and pipes reach the program (they would not through a batch).
  - `SOURCE/` stays off the drive: the package's zip ships beside the game.

  A folder not in the table fails the build rather than being guessed.

  FAT does not tell case apart, so two packages writing the same path in
  different case write the same file. The same bytes twice are fine; different
  bytes fail the build rather than let one package silently overwrite another.
  """

  @dos_dir "FDOS"
  @system_folders ~w(BIN DOC HELP NLS CPI APPINFO)

  # fdnpkg.cfg's `dir` lines: package folder → folder on C: ("" is the root).
  @folders %{
    "PROGS" => "",
    "GUI" => "",
    "ROOT" => "",
    "APPS" => "APPS",
    "EDIT" => "APPS",
    "SOUND" => "APPS",
    "ARCHIVER" => "UTIL",
    "BOOT" => "UTIL",
    "UNIX" => "UTIL",
    "UTIL" => "UTIL",
    "UTILS" => "UTILS",
    "DEVEL" => "DEVEL",
    "GAMES" => "GAMES",
    "NET" => "NET",
    "NETWORK" => "NET",
    "EMULATOR" => "EMULATOR",
    "DRIVERS" => "FDOS/DRIVERS"
  }

  @type content :: binary() | {:file, String.t()}

  @doc "Where a file of a package goes, by its path inside the package zip."
  @spec target(String.t()) :: {:copy, String.t()} | {:link, String.t()} | :skip
  def target(path) do
    [folder | rest] = String.split(path, "/", parts: 2)

    case String.upcase(folder) do
      "SOURCE" ->
        :skip

      "LINKS" ->
        {:link, Path.join([@dos_dir, "LINKS" | Enum.map(rest, &com_name/1)])}

      batlinks when batlinks in ~w(BATLINKS BATLINK) ->
        {:copy, Path.join([@dos_dir, "LINKS" | rest])}

      upper when upper in @system_folders ->
        {:copy, Path.join(@dos_dir, path)}

      upper when is_map_key(@folders, upper) ->
        {:copy, Path.join([@folders[upper] | rest])}

      _ ->
        raise ArgumentError, "#{path}: folder #{folder} is not in FreeDOS's fdnpkg.cfg"
    end
  end

  @doc """
  The launcher for a program: the launcher `code` (assembled `LAUNCH.ASM`)
  followed by the program's full path on C: and a NUL. `program` is the path a
  `LINKS/` file holds (`edit\\mined\\mined.exe`); its folder goes through the
  table above, as the installer's does (`C:\\APPS\\MINED\\MINED.EXE`).
  """
  @spec launcher(binary(), binary()) :: binary()
  def launcher(code, program) do
    relative =
      program
      |> String.trim()
      |> String.replace("\\", "/")
      |> String.trim_leading("/")

    if relative == "", do: raise(ArgumentError, "a launcher names no program")

    # The installer resolves the program's folder through the same table.
    {:copy, mapped} = target(relative)
    path = mapped |> String.replace("/", "\\") |> String.upcase()

    code <> "C:\\" <> path <> <<0>>
  end

  @doc """
  Every file the drive gets, from each package's `{path in zip, content}` list,
  as `%{path on C: => {package, content}}`. A `LINKS/` file's content is read
  to write its launcher with `launcher_code`.
  """
  @spec plan([{String.t(), [{String.t(), content()}]}], binary()) :: %{
          String.t() => {String.t(), content()}
        }
  def plan(packages, launcher_code) do
    {plan, _seen} =
      for {package, files} <- packages, {path, content} <- files, reduce: {%{}, %{}} do
        acc -> place(acc, package, target(path), content, launcher_code)
      end

    resolve_extensions(plan, launcher_code)
  end

  # A LINKS file may name its program without an extension (games\\row4\\row4t);
  # DOS EXEC needs the file's full name, so point at the .COM or .EXE on the drive.
  defp resolve_extensions(plan, code) do
    on_drive = MapSet.new(Map.keys(plan), &String.upcase/1)

    Map.new(plan, fn
      {"FDOS/LINKS/" <> _ = dest, {package, content}} when is_binary(content) ->
        {dest, {package, with_extension(content, code, on_drive)}}

      other ->
        other
    end)
  end

  defp with_extension(content, code, on_drive) do
    with true <- code != "" and String.starts_with?(content, code),
         "C:\\" <> program <-
           String.trim_trailing(
             binary_part(content, byte_size(code), byte_size(content) - byte_size(code)),
             <<0>>
           ),
         "" <- Path.extname(program),
         ext when is_binary(ext) <-
           Enum.find(
             ~w(.COM .EXE),
             &MapSet.member?(on_drive, String.replace(program <> &1, "\\", "/"))
           ) do
      code <> "C:\\" <> program <> ext <> <<0>>
    else
      _ -> content
    end
  end

  defp place(acc, _package, :skip, _content, _code), do: acc

  defp place(acc, package, {:link, dest}, content, code),
    do: place(acc, package, {:copy, dest}, launcher(code, read(content)), code)

  defp place({plan, seen}, package, {:copy, dest}, content, _code) do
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

  defp com_name(file), do: Path.rootname(file) <> ".COM"

  defp read({:file, path}), do: File.read!(path)
  defp read(binary) when is_binary(binary), do: binary
end
