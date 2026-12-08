defmodule Mix.Tasks.Arcade.BuildScummvmEngine do
  @moduledoc """
  Compiles the ScummVM engine to WebAssembly via the official Emscripten backend.

  ScummVM uses a shared engine architecture with dynamic plugins — one engine binary
  serves multiple games. Game data is loaded on-demand via HTTP virtual filesystem
  (not embedded in WASM). This is Pattern D in our arcade architecture.

  The build enables only the 6 engines needed for our freeware games:
  - sky (Beneath a Steel Sky)
  - queen (Flight of the Amazon Queen)
  - lure (Lure of the Temptress)
  - drascula (Drascula: The Vampire Strikes Back)
  - dreamweb (Dreamweb)
  - cge (Soltys)

  Output structure:
      output_dir/
      ├── index.html          # Custom HTML shell
      ├── scummvm.js          # Emscripten glue
      ├── scummvm.wasm        # Engine binary
      ├── scummvm.worker.js   # Web worker (if present)
      ├── plugins/            # Dynamic engine plugins
      │   ├── sky.wasm
      │   ├── queen.wasm
      │   ├── lure.wasm
      │   ├── drascula.wasm
      │   ├── dreamweb.wasm
      │   └── cge.wasm
      ├── data/               # Engine shared data
      │   ├── scummvm.dat
      │   └── index.json
      ├── games/              # Game data (populated by per-game build tasks)
      │   └── index.json
      └── scummvm.ini         # Game configuration
  """

  alias Mix.Tasks.Arcade.HttpIndex

  @scummvm_repo "https://github.com/scummvm/scummvm.git"
  # The commit the served build reports ("ScummVM 2026.2.1gite51035f2").
  @scummvm_ref "e51035f2e79f21ab2b8d1c3536b4c9c2986c7f62"

  @doc "The exact commit this engine is built from."
  @spec refs() :: %{String.t() => String.t()}
  def refs, do: %{"scummvm" => @scummvm_ref}
  @engines "sky,queen,lure,drascula,dreamweb,cge"

  @spec build(String.t()) :: :ok
  def build(output_dir) do
    IO.puts("  Building ScummVM engine (Emscripten)...")
    check_prerequisites!(["emcc", "git", "make", "python3"])

    File.mkdir_p!(output_dir)
    tmpdir = Path.join(System.tmp_dir!(), "scummvm_build_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)

      # Clone ScummVM
      IO.puts("    Cloning ScummVM...")
      clone_at!(@scummvm_repo, @scummvm_ref, "scummvm", tmpdir)
      scummvm_dir = Path.join(tmpdir, "scummvm")

      # Build using official build.sh with only our engines
      IO.puts("    Building WASM engine (this may take several minutes)...")

      # Emscripten ports for OGG/Vorbis — activated via compiler/linker flags.
      # The build.sh passes --enable-ogg/--enable-vorbis to ScummVM's configure,
      # and configure detects the libraries via Emscripten's port system.
      # --enable-mad makes build.sh build libmad itself: Flight of the Amazon
      # Queen's talkie data (queen.1c) holds its voices and music as MP3, and
      # without it the game plays silent.
      ogg_vorbis_flags = "-sUSE_OGG=1 -sUSE_VORBIS=1"

      cmd!(
        "bash",
        [
          "dists/emscripten/build.sh",
          "build",
          "--verbose",
          "--enable-ogg",
          "--enable-vorbis",
          "--enable-mad",
          "--disable-all-engines",
          "--enable-engine=#{@engines}"
        ],
        cd: scummvm_dir,
        env: [
          {"CFLAGS", ogg_vorbis_flags},
          {"CXXFLAGS", ogg_vorbis_flags},
          {"LDFLAGS", ogg_vorbis_flags}
        ]
      )

      # Generate distribution
      IO.puts("    Generating distribution...")
      cmd!("bash", ["dists/emscripten/build.sh", "dist"], cd: scummvm_dir)

      # Copy build output to final directory
      dist_dir = Path.join(scummvm_dir, "build-emscripten")
      copy_engine_output!(dist_dir, output_dir)

      # Create games/ directory for per-game data
      games_dir = Path.join(output_dir, "games")
      File.mkdir_p!(games_dir)
      HttpIndex.generate(games_dir)

      # Generate scummvm.ini with all game entries
      write_scummvm_ini!(output_dir)

      # Generate root index.json (needed for HTTP filesystem to find scummvm.ini, data/, games/)
      HttpIndex.generate(output_dir)

      IO.puts("  ScummVM engine build complete.")
    after
      IO.puts("  Cleaning up temp directory...")
      File.rm_rf!(tmpdir)
    end

    :ok
  end

  @spec engine_built?(String.t()) :: boolean()
  def engine_built?(engine_dir) do
    File.exists?(Path.join(engine_dir, "scummvm.wasm"))
  end

  defp copy_engine_output!(dist_dir, output_dir) do
    # Core engine files
    for file <- ["scummvm.js", "scummvm.wasm", "scummvm.worker.js"] do
      src = Path.join(dist_dir, file)

      if File.exists?(src) do
        File.cp!(src, Path.join(output_dir, file))
        IO.puts("    #{file} (#{format_size(File.stat!(src).size)})")
      end
    end

    # Verify essential files exist
    unless File.exists?(Path.join(output_dir, "scummvm.wasm")) do
      raise "scummvm.wasm not found in build output — build may have failed"
    end

    # Patch scummvm.js: always refresh scummvm.ini from server (not IndexedDB cache)
    patch_scummvm_js!(output_dir)

    # Copy HTML shell
    copy_html_shell!(dist_dir, output_dir)

    # Copy plugins directory
    copy_plugins!(dist_dir, output_dir)

    # Copy data directory
    copy_data!(dist_dir, output_dir)
  end

  defp patch_scummvm_js!(output_dir) do
    js_path = Path.join(output_dir, "scummvm.js")
    js = File.read!(js_path)

    # 1. Remove the "if not exists" check so scummvm.ini is always refreshed
    #    from the server, not from a stale IndexedDB copy.
    js =
      String.replace(
        js,
        ~s|if(!FS.analyzePath(settingsPath).exists){const response=await fetch("scummvm.ini")|,
        ~s|{const response=await fetch("scummvm.ini?t="+Date.now())|
      )

    # 2. Close the replaced block correctly (remove the extra closing brace
    #    from the original if block — the new code uses { } instead of if(){})
    File.write!(js_path, js)
    IO.puts("    scummvm.js patched (always refresh scummvm.ini)")
  end

  defp copy_html_shell!(_dist_dir, output_dir) do
    # Always use our custom shell — the official ScummVM HTML shell references
    # missing assets (logo.svg, manifest.json) and we need to inject a fetch
    # interceptor for URL rewriting (ScummVM uses absolute paths like /data/
    # which must be rewritten to relative paths for our /arcade/scummvm/ prefix).
    write_default_shell!(output_dir)
  end

  defp copy_plugins!(dist_dir, output_dir) do
    plugins_src = Path.join(dist_dir, "plugins")

    if File.dir?(plugins_src) do
      plugins_dest = Path.join(output_dir, "plugins")
      File.mkdir_p!(plugins_dest)
      copy_wasm_plugins!(plugins_src, plugins_dest)
      HttpIndex.generate(plugins_dest)
    else
      IO.puts("    WARNING: No plugins/ directory found in build output")
    end
  end

  defp copy_wasm_plugins!(src_dir, dest_dir) do
    src_dir
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, ".wasm"))
    |> Enum.each(fn entry ->
      src = Path.join(src_dir, entry)
      File.cp!(src, Path.join(dest_dir, entry))
      IO.puts("    plugins/#{entry} (#{format_size(File.stat!(src).size)})")
    end)
  end

  defp copy_data!(dist_dir, output_dir) do
    data_src = Path.join(dist_dir, "data")

    if File.dir?(data_src) do
      data_dest = Path.join(output_dir, "data")
      File.mkdir_p!(data_dest)
      copy_regular_files!(data_src, data_dest, "data")
      HttpIndex.generate(data_dest)
    else
      IO.puts("    WARNING: No data/ directory found in build output")
    end
  end

  defp copy_regular_files!(src_dir, dest_dir, label) do
    src_dir
    |> File.ls!()
    |> Enum.each(fn entry ->
      src = Path.join(src_dir, entry)

      if File.regular?(src) do
        File.cp!(src, Path.join(dest_dir, entry))
        IO.puts("    #{label}/#{entry} (#{format_size(File.stat!(src).size)})")
      end
    end)
  end

  # The talkies (Beneath a Steel Sky, Flight of the Amazon Queen, Drascula, Dreamweb)
  # speak and also show their lines: a player without sound still reads them.
  defp write_scummvm_ini!(output_dir) do
    ini = """
    [scummvm]
    browser_lastpath=/data/games
    fullscreen=true
    gfx_mode=normal
    aspect_ratio=true

    [bass]
    engineid=sky
    gameid=sky
    description=Beneath a Steel Sky (CD)
    path=/data/games/bass
    language=en
    platform=pc
    subtitles=true
    speech_mute=false

    [fotaq]
    engineid=queen
    gameid=queen
    description=Flight of the Amazon Queen (CD/Talkie)
    path=/data/games/fotaq
    language=en
    platform=pc
    subtitles=true
    speech_mute=false

    [lure]
    engineid=lure
    gameid=lure
    description=Lure of the Temptress
    path=/data/games/lure
    language=en
    platform=pc

    [drascula]
    engineid=drascula
    gameid=drascula
    description=Drascula: The Vampire Strikes Back
    path=/data/games/drascula
    language=en
    platform=pc
    subtitles=true
    speech_mute=false

    [dreamweb]
    engineid=dreamweb
    gameid=dreamweb
    description=Dreamweb (CD)
    path=/data/games/dreamweb
    language=en
    platform=pc
    subtitles=true
    speech_mute=false

    [soltys]
    engineid=cge
    gameid=soltys
    description=Soltys (English)
    path=/data/games/soltys
    language=en
    platform=pc
    """

    File.write!(Path.join(output_dir, "scummvm.ini"), ini)
    IO.puts("    scummvm.ini (6 game entries)")
  end

  defp write_default_shell!(output_dir) do
    html = ~S"""
    <!doctype html>
    <html lang="en-us">
    <head>
    <meta charset="utf-8">
    <title>ScummVM</title>
    <style>
    *{margin:0;padding:0;box-sizing:border-box}
    html,body{width:100%;height:100%;overflow:hidden;background:#000}
    canvas#canvas{display:block;width:100%;height:100%;outline:0}
    #loading{position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);
    text-align:center;color:#e0e0e0;font-family:Arial,sans-serif;z-index:10}
    .spinner{height:50px;width:50px;margin:0 auto;animation:rotation .8s linear infinite;
    border-left:10px solid #334;border-right:10px solid #334;border-bottom:10px solid #334;
    border-top:10px solid #c60;border-radius:100%}
    @keyframes rotation{from{transform:rotate(0)}to{transform:rotate(360deg)}}
    </style>
    </head>
    <body>
    <div id="loading">
    <div class="spinner"></div>
    <p><strong>ScummVM</strong></p>
    <div id="status">Downloading...</div>
    <progress hidden id="progress" max="100" value="0"></progress>
    </div>
    <canvas id="canvas" oncontextmenu="event.preventDefault()" tabindex="-1"></canvas>
    <script>
    // ScummVM HTTP filesystem mounts at DATA_PATH="/data" and uses absolute paths
    // like /data/index.json, /data/games/bass/SKY.DSK for fetch() calls.
    // When served under a prefix (e.g. /arcade/scummvm/), we strip the /data/ prefix
    // and prepend the document base path so fetches resolve correctly.
    (function(){
      var base=document.currentScript.ownerDocument.location.pathname.replace(/\/[^\/]*$/,"/");
      var orig=window.fetch;
      window.fetch=function(url,opts){
        if(typeof url==="string"){
          if(url.startsWith("/data/")){
            url=base+url.substring(6);
          }else if(url.startsWith("/games/")){
            url=base+"games/"+url.substring(7);
          }
        }
        return orig.call(this,url,opts);
      };
    })();
    </script>
    <script>
    var statusElement=document.getElementById("status"),
        progressElement=document.getElementById("progress"),
        loadingElement=document.getElementById("loading"),
        canvasElement=document.getElementById("canvas");
    var Module={
      print:function(){console.log(Array.prototype.slice.call(arguments).join(" "));},
      canvas:canvasElement,
      arguments:[],
      setStatus:function(e){
        if(!Module.setStatus.last)Module.setStatus.last={time:Date.now(),text:""};
        if(e===Module.setStatus.last.text)return;
        var t=e.match(/([^(]+)\((\d+(\.\d+)?)\/(\d+)\)/),n=Date.now();
        if(t&&n-Module.setStatus.last.time<30)return;
        Module.setStatus.last.time=n;Module.setStatus.last.text=e;
        if(t){e=t[1];progressElement.value=100*parseInt(t[2]);
        progressElement.max=100*parseInt(t[4]);progressElement.hidden=false;
        }else{progressElement.hidden=true;
        if(!e){loadingElement.style.display="none";canvasElement.focus();}}
        statusElement.innerHTML=e;
      },
      totalDependencies:0,
      monitorRunDependencies:function(e){
        this.totalDependencies=Math.max(this.totalDependencies,e);
        Module.setStatus(e?"Preparing... ("+(this.totalDependencies-e)+"/"+this.totalDependencies+")":"All downloads complete.");
      }
    };
    // Parse URL fragment for auto-start: index.html#-p /data/games/bass/ sky
    if(window.location.hash.length>0){
      var params=decodeURI(window.location.hash.substring(1)).split(" ");
      params.forEach(function(p){Module.arguments.push(p);});
    }
    Module.setStatus("Downloading...");
    window.onerror=function(){Module.setStatus("Exception thrown, see JavaScript console");
      loadingElement.style.display="none";
      Module.setStatus=function(e){if(e)console.error("[post-exception status] "+e);}};
    </script>
    <script async src="scummvm.js"></script>
    </body>
    </html>
    """

    File.write!(Path.join(output_dir, "index.html"), html)
  end

  defp check_prerequisites!(commands) do
    for cmd <- commands do
      unless System.find_executable(cmd) do
        raise "Required command '#{cmd}' not found in PATH.\nFor Emscripten: source <emsdk>/emsdk_env.sh"
      end
    end
  end

  # A shallow clone of exactly `ref`, never whatever the branch points at today.
  defp clone_at!(repo, ref, dir, cwd) do
    path = Path.join(cwd, dir)
    File.mkdir_p!(path)
    cmd!("git", ["init", "--quiet"], cd: path)
    cmd!("git", ["fetch", "--quiet", "--depth=1", repo, ref], cd: path)
    cmd!("git", ["checkout", "--quiet", "FETCH_HEAD"], cd: path)
  end

  defp cmd!(command, args, opts) do
    cd = Keyword.get(opts, :cd, ".")
    env = Keyword.get(opts, :env, [])

    sys_opts =
      [cd: cd, stderr_to_stdout: true] ++
        if(env != [], do: [env: env], else: [])

    case System.cmd(command, args, sys_opts) do
      {_output, 0} -> :ok
      {output, code} -> raise "#{command} failed (exit #{code}):\n#{output}"
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
