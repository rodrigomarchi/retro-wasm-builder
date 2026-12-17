defmodule Mix.Tasks.Arcade.TouchPadTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.TouchPad

  # Shapes of the shells the engines ship: minified Emscripten (Dwasm, Qwasm)
  # and the hand-written ones (Quake II, Wolf3D, Half-Life, ScummVM).
  @minified ~s(<!doctypehtml><html lang=en-us><head><meta charset=utf-8><title>Dwasm</title><style>body{margin:0}</style></head><body><canvas class=emscripten id=canvas tabindex=-1></canvas><script>var Module={}</script><script async src=index.js></script></body></html>)

  @pretty """
  <!doctype html>
  <html lang="en-us">
  <head>
  <meta charset="utf-8">
  <title>Half-Life: Uplink</title>
  </head>
  <body>
  <canvas id="canvas" tabindex="-1"></canvas>
  <script src="fflate.min.js"></script>
  <script src="raw.js"></script>
  <script>Xash3D({canvas: document.getElementById("canvas")});</script>
  </body>
  </html>
  """

  describe "inject/3" do
    for {name, html} <- [minified: @minified, pretty: @pretty] do
      @html html

      test "inserts the viewport, stylesheet and script once (#{name})" do
        out = TouchPad.inject(@html, "doom", "v1")

        assert count(out, ~s(<meta name="viewport")) == 1
        assert count(out, ~s(<link rel="stylesheet" href="touchpad.css?v=v1">)) == 1
        assert count(out, ~s(<script src="touchpad.js?v=v1" data-profile="doom"></script>)) == 1
        assert count(out, "<!-- rhc-touch:begin -->") == 2
        assert count(out, "<!-- rhc-touch:end -->") == 2

        [head, body] = String.split(out, "</head>")
        assert head =~ "touchpad.css"
        refute head =~ "touchpad.js"
        assert body =~ ~r/touchpad\.js[^<]*<\/script><!-- rhc-touch:end --><\/body>/
      end

      test "is idempotent on a re-run (#{name})" do
        once = TouchPad.inject(@html, "doom", "v1")
        assert TouchPad.inject(once, "doom", "v1") == once
      end

      test "a re-run with a new version or profile replaces the old tags (#{name})" do
        again = @html |> TouchPad.inject("doom", "v1") |> TouchPad.inject("quake", "v2")

        assert again == TouchPad.inject(@html, "quake", "v2")
        refute again =~ "v1"
        refute again =~ ~s(data-profile="doom")
      end

      test "changes nothing else in the page (#{name})" do
        out = TouchPad.inject(@html, "doom", "v1")
        assert TouchPad.strip(out) == @html
      end
    end

    test "raises on a page without </head> or </body>" do
      assert_raise ArgumentError, fn -> TouchPad.inject("<body></body>", "doom", "v1") end
      assert_raise ArgumentError, fn -> TouchPad.inject("<head></head>", "doom", "v1") end
    end
  end

  describe "strip/1" do
    test "leaves a page without our tags unchanged" do
      assert TouchPad.strip(@minified) == @minified
      assert TouchPad.strip(@pretty) == @pretty
      refute TouchPad.injected?(@pretty)
    end
  end

  describe "install/2" do
    @tag :tmp_dir
    test "copies the assets beside the game and injects them", %{tmp_dir: dir} do
      File.write!(Path.join(dir, "index.html"), @minified)

      :ok = TouchPad.install(dir, "doom_shareware")
      first = File.read!(Path.join(dir, "index.html"))
      :ok = TouchPad.install(dir, "doom_shareware")

      assert File.read!(Path.join(dir, "index.html")) == first
      assert TouchPad.injected?(first)
      assert first =~ ~s(data-profile="doom")
      assert File.regular?(Path.join(dir, "touchpad.js"))
      assert File.regular?(Path.join(dir, "touchpad.css"))
      assert TouchPad.strip(first) == @minified
    end
  end

  describe "profiles/0" do
    test "covers every packaged title and names a profile touchpad.js defines" do
      js = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.js", __DIR__))

      for {_game, profile} <- TouchPad.profiles() do
        assert js =~ ~r/^    #{profile}: \{/m, "touchpad.js has no #{profile} profile"
      end

      assert map_size(TouchPad.profiles()) == 14
    end

    test "the Atari ST PC's pad plays its games: arrows, Fire as Space, Esc, Enter, the phone's keyboard" do
      js = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.js", __DIR__))
      assert TouchPad.profiles()["atarist"] == "atarist"
      [atarist] = Regex.run(~r/^    atarist: \{.*?^    \}/ms, js)
      assert atarist =~ ~s(picture: "EstyJsOutput")
      assert atarist =~ ~s(area: "stage")
      assert atarist =~ "dpad: FPS_MOVE"
      assert atarist =~ ~s(["Fire", ["space"], "big"])
      assert atarist =~ ~s(["Esc", ["esc"]])
      assert atarist =~ ~s(["Keys", [], "keyboard"])
      # A tap is the ST's mouse button held while the finger is down.
      assert atarist =~ "pictureMouse: true"
      assert js =~ "if (profile.pictureMouse ||"
      # Rayoïd is played with Z, X, the right Shift and /: its own buttons.
      assert atarist =~ ~s(gameParam: "disk")
      assert js =~ ~s(rayoid: {)
      assert js =~ ~s(shiftRight: ["Shift", "ShiftRight", 901, 2])
      # The press waits for the ST's pointer to reach the finger.
      assert js =~ "var pressLead = profile.pictureMouse ? 200 : 0;"
      assert js =~ "var leftPress = profile.pictureMouse ? 60 : LEFT_PRESS_MS;"
    end

    test "a profile's area keeps the picture and the pad inside it, clear of the page's bars" do
      js = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.js", __DIR__))
      css = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.css", __DIR__))
      assert js =~ "profile.area && document.getElementById(profile.area)"
      assert js =~ ~s(var pictureId = profile.picture || "canvas";)
      assert css =~ "html.rhc-touch .rhc-picture"
      assert css =~ "var(--rhc-area-bottom, 0px)"
    end

    test "the point-and-click pad has a button for the right click a phone lacks" do
      js = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.js", __DIR__))
      [_, scummvm] = Regex.run(~r/^    scummvm: \{(.*?)^    \}/ms, js)

      assert scummvm =~ ~S|["Action", [], "rightclick"]|
      assert js =~ ~S|spec[2] === "rightclick"|
      assert js =~ ~S|mouse("mousedown", at.x, at.y, 2, 2)|
    end

    test "a touch on the point-and-click picture holds the left button while the finger is down" do
      js = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.js", __DIR__))

      assert js =~ ~S|mouse("mousedown", x, y, 0, 1)|
      assert js =~ ~S|Math.max(0, pressLead + leftPress - (Date.now() - at.since))|
    end

    test "the point-and-click pad can open the phone's keyboard and type into the game" do
      js = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.js", __DIR__))
      [_, scummvm] = Regex.run(~r/^    scummvm: \{(.*?)^    \}/ms, js)

      assert scummvm =~ ~S|["Keys", [], "keyboard"]|
      assert js =~ ~S|typing.addEventListener("input"|
      assert js =~ ~S|sendKey(KEYS.enter, 13)|
    end

    test "ScummVM's page keeps one keyboard listener, so a key reaches the game once" do
      js = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.js", __DIR__))
      [_, scummvm] = Regex.run(~r/^    scummvm: \{(.*?)^    \}/ms, js)

      assert scummvm =~ "singleKeyListener: true"
      assert js =~ ~S|if (profile.singleKeyListener) singleKeyListener();|
    end

    test "the point-and-click pad can answer no to a quit prompt" do
      js = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.js", __DIR__))
      [_, scummvm] = Regex.run(~r/^    scummvm: \{(.*?)^    \}/ms, js)

      assert scummvm =~ ~S|["No", ["n"]]|
      assert js =~ ~S|n: ["n", "KeyN", 78, 0]|
    end

    test "Lure's pad moves its verb menus up and down, which a finger cannot" do
      js = File.read!(Path.expand("../../../../priv/touch_pad/touchpad.js", __DIR__))
      [_, scummvm] = Regex.run(~r/^    scummvm: \{(.*?)^    \}/ms, js)

      assert scummvm =~ ~S|lure: { actions: [["▲", ["up"]], ["▼", ["down"]]] }|
      assert js =~ ~S|profile.forGame && profile.forGame[gameName()]|
      assert js =~ ~S|decodeURIComponent(location.hash.slice(1))|
    end
  end

  defp count(haystack, needle), do: length(String.split(haystack, needle)) - 1
end
