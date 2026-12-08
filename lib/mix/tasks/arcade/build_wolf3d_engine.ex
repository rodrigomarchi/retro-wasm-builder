defmodule Mix.Tasks.Arcade.BuildWolf3dEngine do
  @moduledoc """
  Compiles the ECWolf-JS (ECWolf → WebAssembly) engine with game data embedded.

  Unlike Dwasm/Qwasm, ECWolf-JS embeds game data during the link step via
  Emscripten's `--preload` flags. This means engine + game data must be compiled
  together. The output directory will contain:
  - index.html (custom clean shell referencing ecwolf.js)
  - ecwolf.js, ecwolf.wasm (engine — kept with original names to preserve internal references)
  - ecwolf.data (preloaded filesystem with ecwolf.pk3 + game data)

  Each Wolf3D game variant requires a separate build call with its own game data.
  """

  @ecwolf_repo "https://github.com/54ac/ecwolf-js.git"
  @ecwolf_ref "7a635c89225686bab870513e3c4441f07585b473"

  @doc "The exact commit this engine is built from."
  @spec refs() :: %{String.t() => String.t()}
  def refs, do: %{"ecwolf_js" => @ecwolf_ref}

  @spec build(String.t(), String.t()) :: :ok
  def build(output_dir, game_data_dir) do
    IO.puts("  Building ECWolf-JS (ECWolf -> WASM)...")
    check_prerequisites!(["emcc", "emcmake", "cmake", "git", "make", "zip"])

    File.mkdir_p!(output_dir)
    tmpdir = Path.join(System.tmp_dir!(), "ecwolf_build_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)

      # Clone ECWolf-JS
      IO.puts("    Cloning ECWolf-JS...")
      clone_at!(@ecwolf_repo, @ecwolf_ref, "ecwolf-js", tmpdir)
      ecwolf_dir = Path.join(tmpdir, "ecwolf-js")

      # Build SDL2 for Emscripten
      IO.puts("    Building SDL2 via embuilder...")
      cmd!("embuilder", ["build", "sdl2"], cd: ecwolf_dir)

      # Build ecwolf.pk3 from wadsrc/static and place in js-static/
      prepare_js_static(ecwolf_dir, game_data_dir)

      # WASM build (engine + embedded data)
      build_wasm(ecwolf_dir, output_dir)

      IO.puts("  Wolf3D engine build complete.")
    after
      IO.puts("  Cleaning up temp directory...")
      File.rm_rf!(tmpdir)
    end

    :ok
  end

  defp prepare_js_static(ecwolf_dir, game_data_dir) do
    js_static = Path.join(ecwolf_dir, "js-static")
    File.mkdir_p!(js_static)

    # Build ecwolf.pk3 from wadsrc/static
    IO.puts("    Building ecwolf.pk3...")
    static_dir = Path.join(ecwolf_dir, "wadsrc/static")

    unless File.dir?(static_dir) do
      raise "wadsrc/static not found in ECWolf-JS repo"
    end

    pk3_path = Path.join(js_static, "ecwolf.pk3")
    cmd!("zip", ["-r", pk3_path, "."], cd: static_dir)

    unless File.exists?(pk3_path) do
      raise "ecwolf.pk3 was not generated"
    end

    IO.puts("    ecwolf.pk3 (#{format_size(File.stat!(pk3_path).size)})")

    # Copy game data (shareware .wl1 files) to js-static/iwad/
    iwad_dir = Path.join(js_static, "iwad")
    File.mkdir_p!(iwad_dir)

    copy_regular_files!(game_data_dir, iwad_dir)

    IO.puts("    Game data copied to js-static/iwad/")
  end

  defp build_wasm(ecwolf_dir, output_dir) do
    IO.puts("    Building WASM engine (this may take a few minutes)...")
    build_dir = Path.join(ecwolf_dir, "build")
    File.mkdir_p!(build_dir)

    cmd!(
      "emcmake",
      # ECWolf-JS defaults EMSCRIPTEN_DEBUG to ON: -O0 -g and emrun, whose
      # stdout POSTs to stdio.html the static server refuses.
      # GPL=ON: the GPL edition (DOSBox's OPL emulator), not the one under
      # id's non-free source licence (MAME's).
      ["cmake", "..", "-DCMAKE_BUILD_TYPE=Release", "-DEMSCRIPTEN_DEBUG=OFF", "-DGPL=ON"],
      cd: build_dir
    )

    cmd!("emmake", ["make", "-j#{System.schedulers_online()}"], cd: build_dir)

    # Clean output dir to avoid stale files from previous builds
    clean_output_dir!(output_dir)

    # Keep original filenames (ecwolf.js references ecwolf.wasm and ecwolf.data internally)
    for file <- ["ecwolf.js", "ecwolf.wasm", "ecwolf.data"] do
      src = Path.join(build_dir, file)

      if File.exists?(src) do
        File.cp!(src, Path.join(output_dir, file))
        IO.puts("    #{file} (#{format_size(File.stat!(src).size)})")
      else
        raise "Expected build output #{file} not found in #{build_dir}"
      end
    end

    # Generate a clean index.html shell (replaces default Emscripten template)
    write_clean_shell!(output_dir)
    IO.puts("    index.html (custom shell)")
  end

  defp write_clean_shell!(output_dir) do
    html = ~S"""
    <!doctype html>
    <html lang="en-us">
    <head>
    <meta charset="utf-8">
    <title>ECWolf</title>
    <style>
    body{background-color:#000;color:#e0e0e0;font-family:Arial,sans-serif;margin:0;padding:0}
    div.emscripten{text-align:center}
    canvas.emscripten{border:0 none;background-color:#000;outline:0}
    #loading{position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);text-align:center}
    .spinner{height:50px;width:50px;margin:0 auto;animation:rotation .8s linear infinite;
    border-left:10px solid #334;border-right:10px solid #334;border-bottom:10px solid #334;
    border-top:10px solid #6a6;border-radius:100%}
    @keyframes rotation{from{transform:rotate(0)}to{transform:rotate(360deg)}}
    </style>
    </head>
    <body>
    <div id="loading">
    <div class="spinner"></div>
    <p><strong>Wolfenstein 3D</strong></p>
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
    <script async src="ecwolf.js"></script>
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
