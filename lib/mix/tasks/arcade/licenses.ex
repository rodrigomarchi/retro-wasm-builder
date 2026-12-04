defmodule Mix.Tasks.Arcade.Licenses do
  @shortdoc "Write each arcade game's licence and credits file"

  @moduledoc """
  Gives every player the notices the games and engines ask for: one plain-text
  file per game at `priv/static/arcade/licenses/<game>.txt`, served beside the
  games and linked from the game's sheet in the app.

  A file is assembled from texts written once, by hand, from primary sources:

    * `priv/licenses/games/<game>.txt` — the game data: what is served, who
      holds it, and the terms that let it be given away, quoted verbatim;
    * `priv/licenses/engines/<part>.txt` — each engine or library compiled into
      the page, its licence and the exact source commit built;
    * `priv/licenses/texts/<licence>.txt` — full licence texts the files refer
      to (GPL-2.0.txt), copied beside them as they are.

  A game without its own text is skipped: titles get theirs as they are
  checked. `mix arcade.build` runs it at the end of every build; run it alone
  over an already-built tree:

      mix arcade.licenses                 # every game that has a text
      mix arcade.licenses doom_shareware  # only the named games
  """

  use Mix.Task

  @arcade_dir "priv/static/arcade"
  @texts_dir "priv/licenses"
  @source "https://github.com/rodrigomarchi/retro-wasm-builder"

  # Game → the engines and libraries compiled into its page, in the order the file lists them.
  @parts %{
    "doom_shareware" => ["dwasm", "gl4es"],
    "freedoom1" => ["dwasm", "gl4es"],
    "freedoom2" => ["dwasm", "gl4es"],
    "freedm" => ["dwasm", "gl4es"],
    "chex_quest" => ["dwasm", "gl4es"],
    "hacx" => ["dwasm", "gl4es"],
    "rekkr" => ["dwasm", "gl4es"],
    "quake_shareware" => ["qwasm", "gl4es"],
    "librequake" => ["fteqw"],
    "quake2_shareware" => ["qwasm2", "gl4es"],
    "wolfenstein_3d" => ["ecwolf_js"],
    "halflife_uplink" => ["xash3d_fwgs", "hlsdk_portable", "fflate"],
    "scummvm_bass" => ["scummvm"],
    "scummvm_drascula" => ["scummvm"],
    "scummvm_dreamweb" => ["scummvm"],
    "scummvm_fotaq" => ["scummvm"],
    "scummvm_lure" => ["scummvm"],
    "scummvm_soltys" => ["scummvm"]
  }

  @impl true
  def run(args) do
    games = if args == [], do: Map.keys(@parts), else: args
    write_all(Path.expand(@arcade_dir), games)
    # The static server prefers a file's .gz copy: refresh the copies.
    Mix.Tasks.Arcade.Compress.run([])
  end

  @doc "Writes the file of every named game that has its own text; returns the games written."
  @spec write_all(String.t(), [String.t()]) :: [String.t()]
  def write_all(arcade_dir, games \\ Map.keys(@parts)) do
    out_dir = Path.join(arcade_dir, "licenses")
    File.mkdir_p!(out_dir)

    for text <- Path.wildcard(Path.join([texts_dir(), "texts", "*.txt"])) do
      File.cp!(text, Path.join(out_dir, Path.basename(text)))
    end

    for game <- Enum.sort(games), reduce: [] do
      written ->
        unless Map.has_key?(@parts, game) do
          Mix.raise("Unknown game #{inspect(game)}; known: #{Enum.join(Map.keys(@parts), ", ")}")
        end

        case assemble(game, texts_dir()) do
          {:ok, text} ->
            File.write!(Path.join(out_dir, "#{game}.txt"), text)
            IO.puts("  licences → licenses/#{game}.txt")
            written ++ [game]

          :no_text ->
            IO.puts("  licences: #{game} has no text yet, skipped")
            written
        end
    end
  end

  @doc """
  The licence file of `game`, from the texts in `dir`: the game data's text,
  then each engine's, then where this page's build is. `:no_text` when the game
  has no text of its own; raises when an engine text it needs is missing.
  """
  @spec assemble(String.t(), String.t()) :: {:ok, String.t()} | :no_text
  def assemble(game, dir) do
    game_text = Path.join([dir, "games", "#{game}.txt"])

    if File.regular?(game_text) do
      engines =
        Enum.map(Map.fetch!(@parts, game), fn part ->
          path = Path.join([dir, "engines", "#{part}.txt"])
          File.regular?(path) || Mix.raise("#{game} needs #{path}, which is missing")
          File.read!(path)
        end)

      sections = [File.read!(game_text) | engines] ++ [build_section()]
      {:ok, Enum.map_join(sections, "\n", &section/1)}
    else
      :no_text
    end
  end

  @doc "The games this task knows, with the parts compiled into each."
  @spec parts() :: %{String.t() => [String.t()]}
  def parts, do: @parts

  defp section(text), do: String.duplicate("=", 72) <> "\n\n" <> String.trim(text) <> "\n"

  defp build_section do
    """
    THIS PAGE

    The page, its touch pad and the build that compiles the engines above to
    WebAssembly and packages them with the game's data, unmodified:
    #{@source} (MIT License).
    """
  end

  defp texts_dir, do: Path.expand(@texts_dir)
end
