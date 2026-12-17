defmodule Mix.Tasks.Arcade.TouchPad do
  @shortdoc "Add the on-screen touch pad to the built arcade games"

  @moduledoc """
  Makes the built games playable on a phone without touching the engines.

  The engines ship their own `index.html` shells. This step copies our
  `priv/touch_pad/touchpad.{js,css}` next to each game and adds three tags to
  its `index.html`: a viewport meta and the stylesheet before `</head>`, and the
  script (with the game's key profile in `data-profile`) before `</body>`.
  Desktop browsers ignore the viewport meta and the script does nothing
  without a touch screen, so the desktop page is unchanged. Each insertion is wrapped in `<!-- rhc-touch:begin -->` /
  `<!-- rhc-touch:end -->` markers: a re-run strips them first and inserts them
  again, so the step is idempotent, and removing the marked blocks gives back
  the engine's shell byte for byte.

  `mix arcade.build` runs it at the end of every build. Run it alone to
  re-apply the pad over an already-built tree (no engine is recompiled):

      mix arcade.touch_pad                 # every game in priv/static/arcade
      mix arcade.touch_pad doom_shareware  # only the named games
  """

  use Mix.Task

  @arcade_dir "priv/static/arcade"
  @begin_marker "<!-- rhc-touch:begin -->"
  @end_marker "<!-- rhc-touch:end -->"
  @assets ["touchpad.js", "touchpad.css"]

  # Game directory → key profile in touchpad.js.
  @profiles %{
    "doom_shareware" => "doom",
    "freedoom1" => "doom",
    "freedoom2" => "doom",
    "freedm" => "doom",
    "chex_quest" => "doom",
    "hacx" => "doom",
    "rekkr" => "doom",
    "wolfenstein_3d" => "wolf3d",
    "quake_shareware" => "quake",
    "librequake" => "quake",
    "quake2_shareware" => "quake2",
    "halflife_uplink" => "halflife",
    "scummvm" => "scummvm",
    "atarist" => "atarist"
  }

  @impl true
  def run(args) do
    arcade_dir = Path.expand(@arcade_dir)
    games = if args == [], do: Map.keys(@profiles), else: args

    for game <- Enum.sort(games) do
      game_dir = Path.join(arcade_dir, game)

      cond do
        not Map.has_key?(@profiles, game) ->
          Mix.raise(
            "Unknown game #{inspect(game)}; known: #{Enum.join(Map.keys(@profiles), ", ")}"
          )

        File.regular?(Path.join(game_dir, "index.html")) ->
          install(game_dir, game)
          IO.puts("  touch pad → #{game} (#{@profiles[game]})")

        true ->
          IO.puts("  touch pad: #{game} not built, skipped")
      end
    end

    # The static server prefers a game's .gz copy: refresh the copies of the
    # pages just changed, or browsers would get the pages from before.
    Mix.Tasks.Arcade.Compress.run([])
    :ok
  end

  @doc "Installs the pad into every built game under `arcade_dir`."
  @spec install_all(String.t()) :: :ok
  def install_all(arcade_dir) do
    for {game, _profile} <- Enum.sort(@profiles),
        File.regular?(Path.join([arcade_dir, game, "index.html"])) do
      install(Path.join(arcade_dir, game), game)
    end

    :ok
  end

  @doc "Copies the pad assets into `game_dir` and injects them into its index.html."
  @spec install(String.t(), String.t()) :: :ok
  def install(game_dir, game) do
    profile = Map.fetch!(@profiles, game)

    for asset <- @assets do
      File.cp!(Path.join(source_dir(), asset), Path.join(game_dir, asset))
    end

    html_path = Path.join(game_dir, "index.html")
    html = File.read!(html_path)
    File.write!(html_path, inject(html, profile, version()))
    :ok
  end

  @doc "Game directory → profile map (the games the pad knows)."
  @spec profiles() :: %{String.t() => String.t()}
  def profiles, do: @profiles

  @doc """
  Returns `html` with our tags inserted exactly once (any earlier insertion
  is removed first). `version` is appended to the asset URLs to bust caches.
  """
  @spec inject(String.t(), String.t(), String.t()) :: String.t()
  def inject(html, profile, version) do
    html = strip(html)

    head =
      block(
        ~s(<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover">) <>
          ~s(<link rel="stylesheet" href="touchpad.css?v=#{version}">)
      )

    script =
      block(~s(<script src="touchpad.js?v=#{version}" data-profile="#{profile}"></script>))

    html
    |> insert_before_head_end(head)
    |> insert_before_body_end(script)
  end

  @doc "Removes every block this module inserted."
  @spec strip(String.t()) :: String.t()
  def strip(html) do
    String.replace(html, ~r/#{Regex.escape(@begin_marker)}.*?#{Regex.escape(@end_marker)}/s, "")
  end

  @doc "Whether `html` already carries our tags."
  @spec injected?(String.t()) :: boolean()
  def injected?(html), do: String.contains?(html, @begin_marker)

  defp block(content), do: @begin_marker <> content <> @end_marker

  defp insert_before_head_end(html, block) do
    case :binary.match(html, "</head>") do
      {pos, _} -> splice(html, pos, block)
      :nomatch -> raise ArgumentError, "index.html has no </head>"
    end
  end

  defp insert_before_body_end(html, block) do
    case :binary.matches(html, "</body>") do
      [] -> raise ArgumentError, "index.html has no </body>"
      matches -> splice(html, matches |> List.last() |> elem(0), block)
    end
  end

  defp splice(html, pos, block) do
    binary_part(html, 0, pos) <> block <> binary_part(html, pos, byte_size(html) - pos)
  end

  @doc "The assets' fingerprint, appended to their URLs to bust caches."
  @spec version() :: String.t()
  def version do
    @assets
    |> Enum.map(&File.read!(Path.join(source_dir(), &1)))
    |> :erlang.md5()
    |> Base.encode16(case: :lower)
    |> binary_part(0, 10)
  end

  defp source_dir, do: Application.app_dir(:retro_wasm_builder, "priv/touch_pad")
end
