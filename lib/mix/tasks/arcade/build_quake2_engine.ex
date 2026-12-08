defmodule Mix.Tasks.Arcade.BuildQuake2Engine do
  @moduledoc """
  Compiles the Qwasm2 (Yamagi Quake II → WebAssembly) engine with game data embedded.

  Unlike Qwasm (Quake I) which separates engine from data, Qwasm2 embeds game data
  during the build step via Emscripten's file packager. This means engine + game data
  must be compiled together. The output directory will contain:
  - index.html (custom clean shell)
  - index.js, index.wasm (main engine)
  - index.data (preloaded filesystem with baseq2/)
  - game_baseq2.wasm, ref_soft.wasm, ref_gl1.wasm, ref_gles3.wasm (side modules)

  Each Quake II game variant requires a separate build call with its own game data.
  """

  @qwasm2_repo "https://github.com/GMH-Code/Qwasm2.git"
  @gl4es_repo "https://github.com/ptitSeb/gl4es.git"
  @qwasm2_ref "c9ab09343d587ee36392aaefe29755e9a149e3af"
  @gl4es_ref "8b1a3da5d2331d0f88b70be25963182d46eed857"

  @doc "The exact commits this engine is built from."
  @spec refs() :: %{String.t() => String.t()}
  def refs, do: %{"qwasm2" => @qwasm2_ref, "gl4es" => @gl4es_ref}

  @spec build(String.t(), String.t()) :: :ok
  def build(output_dir, game_data_dir) do
    IO.puts("  Building Qwasm2 (Yamagi Quake II -> WASM)...")
    check_prerequisites!(["emcc", "emmake", "git", "make"])

    File.mkdir_p!(output_dir)
    tmpdir = Path.join(System.tmp_dir!(), "qwasm2_build_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)

      # Clone Qwasm2
      IO.puts("    Cloning Qwasm2...")
      clone_at!(@qwasm2_repo, @qwasm2_ref, "qwasm2", tmpdir)
      qwasm2_dir = Path.join(tmpdir, "qwasm2")

      # Build GL4ES with -fPIC (required for Qwasm2)
      gl4es_dir = build_gl4es(tmpdir)

      # Place game data in wasm/baseq2/ (required before build)
      prepare_game_data(qwasm2_dir, game_data_dir)

      # Build WASM
      IO.puts("    Building WASM engine (this may take a few minutes)...")

      # Qwasm2's upstream Makefile doesn't declare dependencies between side modules
      # (game_baseq2.wasm, ref_*.wasm) and the final link (index.html), so parallel
      # builds race — index.html link starts before side modules finish writing,
      # causing "is not a valid wasm file" errors. Force serial build for Qwasm2.
      cmd!("emmake", ["make", "-j1", "GL4ES_PATH=#{gl4es_dir}"], cd: qwasm2_dir)

      # Clean output dir to avoid stale files
      clean_output_dir!(output_dir)

      # Copy all release artifacts
      release_dir = Path.join(qwasm2_dir, "release")
      copy_release_artifacts(release_dir, output_dir)

      # Generate a clean index.html shell (replaces default Emscripten template)
      write_clean_shell!(output_dir)
      IO.puts("    index.html (custom shell)")

      IO.puts("  Quake II engine build complete.")
    after
      IO.puts("  Cleaning up temp directory...")
      File.rm_rf!(tmpdir)
    end

    :ok
  end

  defp build_gl4es(tmpdir) do
    IO.puts("    Cloning and building GL4ES (with -fPIC)...")
    clone_at!(@gl4es_repo, @gl4es_ref, "gl4es", tmpdir)
    gl4es_dir = Path.join(tmpdir, "gl4es")
    gl4es_build = Path.join(gl4es_dir, "build")
    File.mkdir_p!(gl4es_build)

    # Qwasm2 requires GL4ES built with -fPIC for side module linking
    cmd!(
      "emcmake",
      [
        "cmake",
        "..",
        "-DCMAKE_BUILD_TYPE=RelWithDebInfo",
        "-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
        "-DCMAKE_C_FLAGS=-fPIC",
        "-DNOX11=ON",
        "-DNOEGL=ON",
        "-DSTATICLIB=ON"
      ],
      cd: gl4es_build
    )

    cmd!("make", ["-j#{System.schedulers_online()}"], cd: gl4es_build)
    gl4es_dir
  end

  defp prepare_game_data(qwasm2_dir, game_data_dir) do
    wasm_baseq2 = Path.join(qwasm2_dir, "wasm/baseq2")
    File.mkdir_p!(wasm_baseq2)

    # Copy baseq2/ contents (pak0.pak) from downloaded game data
    source_baseq2 = Path.join(game_data_dir, "baseq2")

    if File.dir?(source_baseq2) do
      copy_regular_files!(source_baseq2, wasm_baseq2)
      IO.puts("    Game data placed in wasm/baseq2/")
    else
      raise "baseq2/ directory not found in #{game_data_dir} — game data download may have failed"
    end
  end

  defp copy_release_artifacts(release_dir, output_dir) do
    # Main artifacts
    main_files = ["index.js", "index.wasm", "index.data"]

    for file <- main_files do
      src = Path.join(release_dir, file)

      if File.exists?(src) do
        File.cp!(src, Path.join(output_dir, file))
        IO.puts("    #{file} (#{format_size(File.stat!(src).size)})")
      else
        raise "Expected build output #{file} not found in #{release_dir}"
      end
    end

    # Side modules (renderers + game logic)
    side_modules = ["game_baseq2.wasm", "ref_soft.wasm", "ref_gl1.wasm", "ref_gles3.wasm"]

    for file <- side_modules do
      src = Path.join(release_dir, file)

      if File.exists?(src) do
        File.cp!(src, Path.join(output_dir, file))
        IO.puts("    #{file} (#{format_size(File.stat!(src).size)})")
      end
    end
  end

  defp write_clean_shell!(output_dir) do
    html = ~S"""
    <!doctype html>
    <html lang="en-us">
    <head>
    <meta charset="utf-8">
    <title>Quake II</title>
    <style>
    body{background-color:#000;color:#e0e0e0;font-family:Arial,sans-serif;margin:0;padding:0}
    div.emscripten{text-align:center}
    canvas.emscripten{border:0 none;background-color:#000;outline:0}
    #loading{position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);text-align:center}
    .spinner{height:50px;width:50px;margin:0 auto;animation:rotation .8s linear infinite;
    border-left:10px solid #334;border-right:10px solid #334;border-bottom:10px solid #334;
    border-top:10px solid #c63;border-radius:100%}
    @keyframes rotation{from{transform:rotate(0)}to{transform:rotate(360deg)}}
    </style>
    </head>
    <body>
    <div id="loading">
    <div class="spinner"></div>
    <p><strong>Quake II</strong></p>
    <div id="status">Downloading...</div>
    <progress hidden id="progress" max="100" value="0"></progress>
    </div>
    <canvas class="emscripten" id="canvas" oncontextmenu="event.preventDefault()" tabindex="-1"></canvas>
    <script>
    var statusElement=document.getElementById("status"),
        progressElement=document.getElementById("progress"),
        loadingElement=document.getElementById("loading"),
        canvasElement=document.getElementById("canvas");
    var Module={
      print:function(){console.log(Array.prototype.slice.call(arguments).join(" "));},
      canvas:canvasElement,
      // Engine arguments from the query, "+map&demo1" for "+map demo1", as
      // the Quake and DOOM pages take them.
      arguments:location.search.length>1?decodeURIComponent(location.search.substring(1)).split("&"):[],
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
    Module.setStatus("Downloading...");
    window.onerror=function(){Module.setStatus("Exception thrown, see JavaScript console");
      loadingElement.style.display="none";
      Module.setStatus=function(e){if(e)console.error("[post-exception status] "+e);}};
    </script>
    <script async src="index.js"></script>
    </body>
    </html>
    """

    File.write!(Path.join(output_dir, "index.html"), html)
  end

  defp clean_output_dir!(dir) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.each(entries, fn entry ->
          File.rm(Path.join(dir, entry))
        end)

      {:error, _} ->
        :ok
    end
  end

  defp copy_regular_files!(src_dir, dest_dir) do
    case File.ls(src_dir) do
      {:ok, entries} -> Enum.each(entries, &copy_if_regular(src_dir, dest_dir, &1))
      {:error, reason} -> raise "Cannot read directory #{src_dir}: #{reason}"
    end
  end

  defp copy_if_regular(src_dir, dest_dir, entry) do
    src = Path.join(src_dir, entry)

    if File.regular?(src) do
      File.cp!(src, Path.join(dest_dir, entry))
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

  defp check_prerequisites!(commands) do
    for cmd <- commands do
      unless System.find_executable(cmd) do
        raise "Required command '#{cmd}' not found in PATH.\nFor Emscripten: source <emsdk>/emsdk_env.sh"
      end
    end
  end

  defp cmd!(command, args, opts) do
    cd = Keyword.get(opts, :cd, ".")

    case System.cmd(command, args, cd: cd, stderr_to_stdout: true) do
      {_output, 0} -> :ok
      {output, code} -> raise "#{command} failed (exit #{code}):\n#{output}"
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
