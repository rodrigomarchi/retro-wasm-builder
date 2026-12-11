defmodule Mix.Tasks.Arcade.Dos.Licenses do
  @moduledoc """
  The part of the DOS PC's licence file that names every package on C:, built
  from the packages themselves when the drive is built (154 hand-written
  entries would drift from the package list).

  For each package: what it is and its version (its `APPINFO/*.LSM`), its
  `Copying-Policy` quoted as the package states it, its licence text and where
  its source is published beside the game.

  The licence text is the package's own file when it brings one (outside its
  `SOURCE/` tree, or failing that inside it). A file that is one of the
  standard licences (GNU GPL/LGPL/FDL/AGPL) points to that full text, shipped
  beside the licence file, instead of being repeated 70 times; any other file
  is quoted as it is. A package with no file gets the full text its policy
  names; for MIT/BSD-style policies the copyright notice is in the package's
  source, published beside; public domain needs none. A package with no file
  and a policy that cannot be placed fails the build.
  """

  @licence_file ~r/(^|\/)(licen[cs]e|copying|copyright|gpl|lgpl|unlicense|uganda)[^\/]*$|\.lic$/i

  @doc "Every full licence text a block may point to (they ship in priv/licenses/texts)."
  @spec standard_texts() :: [String.t()]
  def standard_texts,
    do: ~w(AGPL-3.0.txt Artistic-1.0.txt GFDL-1.1.txt GFDL-1.3.txt GPL-1.0.txt GPL-2.0.txt
           GPL-3.0.txt LGPL-2.0.txt LGPL-2.1.txt LGPL-3.0.txt)

  @doc "The standard full text a licence file is, by its heading, or nil."
  @spec standard_text(binary()) :: String.t() | nil
  def standard_text(content) do
    head = content |> binary_part(0, min(byte_size(content), 600)) |> String.upcase()

    cond do
      head =~ "GNU AFFERO GENERAL PUBLIC LICENSE" -> "AGPL-3.0.txt"
      head =~ "GNU LIBRARY GENERAL PUBLIC LICENSE" -> "LGPL-2.0.txt"
      head =~ "GNU LESSER GENERAL PUBLIC LICENSE" and head =~ "VERSION 3" -> "LGPL-3.0.txt"
      head =~ "GNU LESSER GENERAL PUBLIC LICENSE" -> "LGPL-2.1.txt"
      head =~ "GNU FREE DOCUMENTATION LICENSE" and head =~ "VERSION 1.3" -> "GFDL-1.3.txt"
      head =~ "GNU FREE DOCUMENTATION LICENSE" and head =~ "VERSION 1.1" -> "GFDL-1.1.txt"
      head =~ "GNU GENERAL PUBLIC LICENSE" and head =~ "VERSION 3" -> "GPL-3.0.txt"
      head =~ "GNU GENERAL PUBLIC LICENSE" and head =~ "VERSION 2" -> "GPL-2.0.txt"
      head =~ "GNU GENERAL PUBLIC LICENSE" and head =~ "VERSION 1" -> "GPL-1.0.txt"
      true -> nil
    end
  end

  @doc "What a `Copying-Policy` line asks to ship when the package brings no licence file."
  @spec policy_texts(String.t()) ::
          {:texts, [String.t()]} | :public_domain | :notice_in_source | :unknown
  def policy_texts(policy) do
    p = String.downcase(policy)

    cond do
      p =~ ~r/nethack general public|crawl general public|open watcom|clarified artistic/ ->
        :notice_in_source

      p =~ "affero" ->
        {:texts, ["AGPL-3.0.txt"]}

      p =~ "library general public" ->
        {:texts, ["LGPL-2.0.txt"]}

      p =~ "lesser general public" ->
        {:texts, [if(p =~ "3", do: "LGPL-3.0.txt", else: "LGPL-2.1.txt")]}

      p =~ "free documentation" ->
        {:texts, [if(p =~ "1.3", do: "GFDL-1.3.txt", else: "GFDL-1.1.txt")]}

      p =~ ~r/general public|\bgpl\b/ ->
        {:texts, gpl_texts(p) ++ if(p =~ "artistic", do: ["Artistic-1.0.txt"], else: [])}

      p =~ "artistic" ->
        {:texts, ["Artistic-1.0.txt"]}

      p =~ ~r/public domain|unlicense/ ->
        :public_domain

      p =~
          ~r/\bmit\b|\bbsd\b|fair license|open source|similar to bsd|various|source code available/ ->
        :notice_in_source

      true ->
        :unknown
    end
  end

  defp gpl_texts(p) do
    cond do
      p =~ ~r/2 (&|and) 3|v2 and v3/ -> ["GPL-2.0.txt", "GPL-3.0.txt"]
      p =~ ~r/version 1\b/ -> ["GPL-1.0.txt"]
      p =~ ~r/version 3|\bv3\b|3 or later/ -> ["GPL-3.0.txt"]
      true -> ["GPL-2.0.txt"]
    end
  end

  @doc "Whether a path in a package is a licence file (LICENSE, COPYING, Vim's UGANDA.TXT...)."
  @spec licence_file?(String.t()) :: boolean()
  def licence_file?(path), do: path =~ @licence_file

  @doc """
  The block for one package: `meta` (id, version, title, author, policy),
  its licence files (`[{path in the package, content}]`) and the source
  archives published for it.
  """
  @spec package_block(map(), [{String.t(), binary()}], [String.t()]) :: String.t()
  def package_block(meta, licence_files, sources) do
    head = [
      "#{meta.id} #{meta.version} — #{meta.title}",
      "Author: " <> if(meta.author == "", do: "not stated in the package", else: meta.author),
      "Copying-Policy (from the package): #{meta.policy}",
      "Source: " <> Enum.join(sources, ", ")
    ]

    body =
      case {policy_texts(meta.policy), licence_files} do
        {_, []} -> [policy_line(meta)]
        {{:texts, _}, files} -> [policy_line(meta) | Enum.map(files, &file_section/1)]
        {_, files} -> Enum.map(files, &file_section/1)
      end

    Enum.join(head ++ body, "\n") <> "\n"
  end

  defp policy_line(meta) do
    case policy_texts(meta.policy) do
      {:texts, texts} ->
        "Full text: " <> Enum.map_join(texts, ", ", & &1) <> ", beside this file."

      :public_domain ->
        "Public domain: no licence text applies."

      :notice_in_source ->
        "The copyright notice and licence terms are in the package's source, published beside."

      :unknown ->
        raise "#{meta.id}: no licence file and a Copying-Policy that names no known licence (#{meta.policy})"
    end
  end

  defp file_section({path, content}) do
    case standard_text(content) do
      nil -> "--- #{path} (from the package) ---\n" <> String.trim_trailing(content)
      text -> "#{path} (from the package): #{text}, beside this file."
    end
  end

  @doc """
  The block for one classic program (`Dos.Extras`): what its terms are, who
  owns it, the sentence of its terms that grants passing it on (quoted, with
  where it is written), the full licence texts it names, its source, and the
  text of each licence file it carries on C: (`drive` maps a path on C: to
  its content).
  """
  @spec extra_block(map(), map(), [String.t()]) :: String.t()
  def extra_block(extra, drive, sources) do
    by_upper = Map.new(drive, fn {path, content} -> {String.upcase(path), content} end)

    head = [
      "#{extra.title} — #{Mix.Tasks.Arcade.Dos.Extras.kind_label(extra)}",
      "Owner: #{extra.owner}",
      "Licence: #{extra.licence}",
      "Terms (quoted from #{extra.terms}):",
      "  \"#{extra.grant}\"",
      "Commands: " <> Enum.map_join(extra.commands, ", ", & &1.name)
    ]

    texts =
      for text <- extra.texts, do: "Full text: #{text}, beside this file."

    source =
      case sources do
        [] -> []
        files -> ["Source: " <> Enum.join(files, ", ")]
      end

    files =
      for path <- extra.licence_files do
        content =
          case Map.fetch(by_upper, String.upcase(path)) do
            {:ok, content} -> read(content)
            :error -> raise "#{extra.id}: licence file #{path} is not on C:"
          end

        "--- C:\\#{String.replace(path, "/", "\\")} ---\n" <> String.trim_trailing(content)
      end

    Enum.join(head ++ texts ++ source ++ files, "\n") <> "\n"
  end

  @doc "The part naming the classic programs, after the FreeDOS packages."
  @spec extras_text([map()], map(), (map() -> [String.t()])) :: String.t()
  def extras_text(extras, drive, sources) do
    intro = """
    THE CLASSIC PROGRAMS ON C:

    These are not FreeDOS packages. Each is laid on C: in its own folder exactly
    as its owner released it, and is here because its owner's own published terms
    let anyone pass it on at no charge; the sentence of those terms that says so is
    quoted under its name, with where it is written. Nothing on this PC is sold.

    """

    intro <> Enum.map_join(extras, "\n", &extra_block(&1, drive, sources.(&1)))
  end

  defp read({:file, path}), do: File.read!(path)
  defp read(binary) when is_binary(binary), do: binary

  @doc "Parse an `APPINFO/*.LSM` into the fields the block uses."
  @spec parse_lsm(binary()) :: map()
  def parse_lsm(text) do
    fields =
      for line <- String.split(text, ~r/\r?\n/),
          [key, value] <- [String.split(line, ":", parts: 2)],
          into: %{},
          do: {key |> String.trim() |> String.downcase(), String.trim(value)}

    %{
      title: fields["title"] || "",
      version: fields["version"] || "",
      author: first_present([fields["author"], fields["maintained-by"]]),
      policy: fields["copying-policy"] || ""
    }
  end

  defp first_present(values), do: Enum.find(values, "", &(is_binary(&1) and &1 != ""))

  @doc "The opening of the generated part: what the list is and where the source is."
  @spec intro() :: String.t()
  def intro do
    """
    THE FREEDOS PACKAGES ON C:

    Every package below is FreeDOS 1.4's, from its official repository, unmodified
    (laid on the drive the way the FreeDOS installer does). The source of each is
    published beside this PC, in https://static.retrohexchat.app/arcade/freedos/source/
    (the file named on its "Source:" line): the zip the FreeDOS project ships, which
    holds the package's SOURCE/ tree, or for the DJGPP compiler DJGPP's own source
    archives of the exact releases. The full licence texts named below are in the
    same folder as this file.

    """
  end

  @doc """
  The whole generated part, for the packages on the drive: `extract_dir/<id>`
  holds each unpacked package (without SOURCE/), `zip_dir/<id>.zip` the
  original, and `sources` maps a package to its source archives' file names.
  """
  @spec generate!([map()], String.t(), String.t(), (map() -> [String.t()])) :: String.t()
  def generate!(packages, extract_dir, zip_dir, sources) do
    blocks =
      for package <- packages do
        dir = Path.join(extract_dir, package.id)
        lsm = dir |> Path.join("APPINFO/*.LSM") |> Path.wildcard() |> List.first()

        meta =
          lsm
          |> File.read!()
          |> parse_lsm()
          |> Map.merge(%{id: package.id, version: package.version})

        files =
          own_licence_files(dir) || source_licence_file(Path.join(zip_dir, package.id <> ".zip"))

        package_block(meta, files, sources.(package))
      end

    intro() <> Enum.join(blocks, "\n")
  end

  defp own_licence_files(dir) do
    files =
      for path <- Path.wildcard(Path.join(dir, "**/*")),
          File.regular?(path),
          rel = Path.relative_to(path, dir),
          rel =~ @licence_file,
          do: {rel, File.read!(path)}

    if files == [], do: nil, else: Enum.sort(files)
  end

  # Inside the package's SOURCE/ tree, or a SOURCES.ZIP in it: the first licence file.
  defp source_licence_file(zip) do
    {:ok, entries} = :zip.unzip(String.to_charlist(zip), [:memory])

    direct =
      for {name, bytes} <- entries,
          name = List.to_string(name),
          String.upcase(name) |> String.starts_with?("SOURCE/"),
          name =~ @licence_file,
          do: {name, bytes}

    nested =
      for {name, bytes} <- entries,
          name = List.to_string(name),
          String.upcase(name) |> String.starts_with?("SOURCE/"),
          String.upcase(name) |> String.ends_with?(".ZIP"),
          {:ok, inner} <- [:zip.unzip(bytes, [:memory])],
          {inner_name, inner_bytes} <- inner,
          inner_name = List.to_string(inner_name),
          inner_name =~ @licence_file,
          do: {name <> "/" <> inner_name, inner_bytes}

    (direct ++ nested) |> Enum.sort_by(&String.length(elem(&1, 0))) |> Enum.take(1)
  end
end
