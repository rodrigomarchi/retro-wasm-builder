defmodule Mix.Tasks.Arcade.Dos.SourceIndex do
  @moduledoc """
  The page that lists the DOS PC's source archives in `freedos/source/`: the
  static server does not list folders, so without it nobody could find them.
  One row per archive: a link, what it is the source of, its SHA-256.
  """

  @doc "The index page for `entries` (`%{file, what, sha256}`)."
  @spec html([%{file: String.t(), what: String.t(), sha256: String.t()}]) :: String.t()
  def html(entries) do
    rows =
      Enum.map_join(entries, "\n", fn %{file: file, what: what, sha256: sha} ->
        f = escape(file)

        "<tr><td><a href=\"#{f}\">#{f}</a></td><td>#{escape(what)}</td><td><code>#{escape(sha)}</code></td></tr>"
      end)

    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>DOS Prompt — source code</title>
    <style>
      body { font: 14px/1.4 system-ui, sans-serif; margin: 2em; }
      td { padding: 2px 12px 2px 0; vertical-align: top; }
      code { font-size: 12px; }
    </style>
    </head>
    <body>
    <h1>DOS Prompt — source code</h1>
    <p>The source of every program on the DOS PC: each FreeDOS package as the
    FreeDOS project ships it (its <code>SOURCE/</code> tree inside), DJGPP's own
    source archives for the compiler, and SeaBIOS as built. The licence of each
    is in <a href="../../licenses/freedos.txt">licenses/freedos.txt</a>.</p>
    <table>
    <tr><th>File</th><th>Source of</th><th>SHA-256</th></tr>
    #{rows}
    </table>
    </body>
    </html>
    """
  end

  defp escape(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
