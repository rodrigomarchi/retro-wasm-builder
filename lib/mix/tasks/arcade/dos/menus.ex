defmodule Mix.Tasks.Arcade.Dos.Menus do
  @moduledoc """
  The menus `MENU` opens: Program Manager Eternity (PGME, `C:\\PGME`) with one
  menu per category of the PC's catalogue (`priv/dos/programs.json`), every
  program on it, so "MENU — the programs, by category" is what the PC shows.

  PGME reads every `*.MNU` beside it: an INI file whose `[*]` section names
  the menu (`TYPE=MENU`, an `ID`, a `TITLE`) and whose other sections are its
  items (`CLASS=PROGRAM`, the `FILE` it runs, the menu's `GROUP`). Menus are
  listed by title, in a panel about twenty characters wide, so titles stay
  short. With PGME's default theme the mouse switches menus (a click on a
  title); the arrows and Enter pick and run a program. FreeDOS's own menus (`FD-*.MNU`) point at the paths of a
  full FreeDOS install, which this PC does not have, and hide every item whose
  file is missing (`HIDE=AUTO`): they are left off the drive.

  Each item runs a batch of its own, `C:\\RHC\\MENU\\<ID>.BAT`: the program's
  folder, its setup lines, its command and what follows it — the very steps
  `make test.dos.programs` proves on the PC — then back to `C:\\`. A program
  that only prints (a compiler run, a sum) waits for a key before PGME comes
  back (`WAIT=FOREVER`).
  """

  alias Mix.Tasks.Arcade.Dos.Image

  # The catalogue's categories, as their menus are titled.
  @titles %{
    "desktops" => "Desktops",
    "tools" => "Tools",
    "editors" => "Editors",
    "programming" => "Programming",
    "adventures" => "Adventures",
    "action" => "Action games",
    "puzzles" => "Puzzles"
  }

  @doc "The menu files and their items' batches, from the catalogue's programs."
  @spec files([map()]) :: %{String.t() => String.t()}
  def files(programs) do
    items = Enum.flat_map(programs, &items/1)

    batches =
      for item <- items, into: %{}, do: {"RHC/MENU/#{item.id}.BAT", Image.dos_lines(batch(item))}

    menus =
      for {category, entries} <- Enum.group_by(items, & &1.category), into: %{} do
        {"PGME/#{menu_id(category)}.MNU", Image.dos_lines(menu(category, entries))}
      end

    Map.merge(batches, menus)
  end

  @doc "The drive without FreeDOS's own PGME menus, which name paths this PC has not got."
  @spec drop_defaults(map()) :: map()
  def drop_defaults(files),
    do: Map.reject(files, fn {path, _} -> String.upcase(path) =~ ~r{\APGME/FD-[^/]*\.MNU\z} end)

  @doc "A category's menu ID: eight characters at most, as PGME's IDs are."
  @spec menu_id(String.t()) :: String.t()
  def menu_id(category), do: "RHC-" <> (category |> String.upcase() |> binary_part(0, 4))

  # A program and its variants (Zork II and III), each an item of its own.
  defp items(program) do
    main = %{
      id: item_id(program.id),
      category: program.category,
      title: program.title,
      folder: program.folder,
      setup: program[:setup] || [],
      command: program.command,
      after: program[:after] || [],
      prints: program.quit[:sequence] in [nil, ""] and is_nil(program.quit[:manual])
    }

    variants =
      for variant <- program[:variants] || [] do
        %{main | id: item_id(variant.command), title: variant.title, command: variant.command}
      end

    [main | variants]
  end

  defp item_id(name), do: name |> String.upcase() |> String.slice(0, 8)

  defp batch(item) do
    folder = if item.folder == "", do: [], else: ["CD #{item.folder}"]

    Enum.join(
      ["@ECHO OFF", "C:"] ++ folder ++ item.setup ++ [item.command] ++ item.after ++ ["CD \\"],
      "\n"
    ) <> "\n"
  end

  defp menu(category, entries) do
    title = Map.fetch!(@titles, category)

    head = """
    [*]
            DESCRIPTION=#{title}
            ID=#{menu_id(category)}
            MERGE=
            TITLE=* #{title}
            TYPE=MENU
            WRITABLE=no
            HIDE=AUTO
    """

    body =
      for entry <- Enum.sort_by(entries, &String.downcase(&1.title)) do
        """

        [#{entry.id}]
                CLASS=PROGRAM
                FILE=C:\\RHC\\MENU\\#{entry.id}.BAT
                GROUP=#{menu_id(category)}
                HIDE=AUTO
                TITLE=#{entry.title}
                WAIT=#{if entry.prints, do: "FOREVER", else: "NO"}
        """
      end

    head <> Enum.join(body)
  end
end
