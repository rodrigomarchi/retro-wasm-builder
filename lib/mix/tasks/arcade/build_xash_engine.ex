defmodule Mix.Tasks.Arcade.BuildXashEngine do
  @moduledoc """
  Downloads pre-compiled Xash3D-FWGS WASM engine and bundles with game data.

  The engine comes pre-compiled from the `xash3d-fwgs` npm package; the game
  logic (hl/client) is compiled here from FWGS's hlsdk-portable with Emscripten,
  pinned to the commit the engine package was built against. Like ECWolf-JS,
  engine + game data are packaged together with a custom HTML shell.

  The Xash3D engine uses modularized Emscripten (factory function) with dynamic WASM
  module loading, so standard `file_packager.py` isn't compatible. Game data is loaded
  at runtime from a ZIP archive using fflate.

  Output directory will contain:
  - index.html (custom shell — loading screen + engine initialization)
  - raw.js (Xash3D Emscripten glue — factory function)
  - fflate.min.js (ZIP decompression library, ~8 KB)
  - xash.wasm, filesystem_stdio.wasm, libref_webgl2.wasm (engine modules)
  - libmenu.wasm (menu system)
  - hl_emscripten_wasm32.wasm, client_emscripten_wasm32.wasm (game logic)
  - extras.pk3 (engine supplementary assets)
  - delta.lst (network encoding config — missing from Uplink demo, from Valve SDK)
  - valve.zip (game data archive)
  """

  @xash_tarball "https://registry.npmjs.org/xash3d-fwgs/-/xash3d-fwgs-1.2.2.tgz"
  # The hlsdk-portable npm package (0.1.2, built from this commit) was
  # unpublished; master's DLLs crash this engine ("null function") on a map.
  @hlsdk_repo "https://github.com/FWGS/hlsdk-portable.git"
  @hlsdk_commit "5fae1fb"
  @fflate_url "https://cdn.jsdelivr.net/npm/fflate@0.8.2/umd/index.js"

  # delta.lst defines network data encoding — required by Xash3D but missing from
  # the 1999 Uplink demo. Source: official Valve Half-Life SDK (half-life/network/delta.lst).
  @delta_lst_url "https://raw.githubusercontent.com/ValveSoftware/halflife/master/network/delta.lst"

  # Files to extract from xash3d-fwgs npm package (paths match tarball structure)
  @xash_files %{
    "package/dist/raw.js" => "raw.js",
    "package/dist/xash.wasm" => "xash.wasm",
    "package/dist/filesystem_stdio.wasm" => "filesystem_stdio.wasm",
    "package/dist/libref_webgl2.wasm" => "libref_webgl2.wasm",
    "package/dist/libmenu.wasm" => "libmenu.wasm",
    "package/dist/valve/extras.pk3" => "extras.pk3"
  }

  # waf outputs of hlsdk-portable
  @hlsdk_files %{
    "build/dlls/hl_emscripten_wasm32.wasm" => "hl_emscripten_wasm32.wasm",
    "build/cl_dll/client_emscripten_wasm32.wasm" => "client_emscripten_wasm32.wasm"
  }

  @spec build(String.t(), String.t()) :: :ok
  def build(output_dir, game_data_dir) do
    IO.puts("  Building Xash3D (Half-Life → WASM)...")
    check_prerequisites!(["curl", "tar", "git", "python3", "emcc"])

    File.mkdir_p!(output_dir)
    tmpdir = Path.join(System.tmp_dir!(), "xash_build_#{System.unique_integer([:positive])}")

    try do
      File.mkdir_p!(tmpdir)

      # Download and extract engine artifacts
      download_xash_engine(tmpdir, output_dir)
      build_hlsdk(tmpdir, output_dir)
      download_fflate(output_dir)

      # Download supplementary files missing from Uplink demo
      download_delta_lst(output_dir)

      # Copy game data
      copy_game_data(game_data_dir, output_dir)

      # Write custom HTML shell
      write_clean_shell!(output_dir)
      IO.puts("    index.html (custom shell)")

      IO.puts("  Xash3D engine build complete.")
    after
      IO.puts("  Cleaning up temp directory...")
      File.rm_rf!(tmpdir)
    end

    :ok
  end

  defp download_xash_engine(tmpdir, output_dir) do
    IO.puts("    Downloading xash3d-fwgs@1.2.2...")
    tarball = Path.join(tmpdir, "xash3d-fwgs.tgz")
    download_file!(@xash_tarball, tarball)

    extract_dir = Path.join(tmpdir, "xash3d-fwgs")
    File.mkdir_p!(extract_dir)
    cmd!("tar", ["xzf", tarball, "-C", extract_dir])

    for {src_path, dest_name} <- @xash_files do
      src = Path.join(extract_dir, src_path)

      unless File.exists?(src) do
        raise "Expected file #{src_path} not found in xash3d-fwgs package"
      end

      dest = Path.join(output_dir, dest_name)
      File.cp!(src, dest)
      IO.puts("    #{dest_name} (#{format_size(File.stat!(src).size)})")
    end
  end

  defp build_hlsdk(tmpdir, output_dir) do
    IO.puts("    Building hlsdk-portable@#{@hlsdk_commit} (Emscripten)...")
    src = Path.join(tmpdir, "hlsdk-portable")
    cmd!("git", ["clone", "--quiet", @hlsdk_repo, src])
    cmd!("git", ["-C", src, "checkout", "--quiet", @hlsdk_commit])
    cmd!("git", ["-C", src, "submodule", "update", "--init", "--quiet"])

    cmd!("python3", [Path.join(src, "waf"), "configure", "-T", "release", "--emscripten"],
      cd: src
    )

    cmd!("python3", [Path.join(src, "waf"), "build"], cd: src)

    for {src_path, dest_name} <- @hlsdk_files do
      built = Path.join(src, src_path)

      unless File.exists?(built) do
        raise "Expected #{src_path} not built by hlsdk-portable"
      end

      dest = Path.join(output_dir, dest_name)
      File.cp!(built, dest)
      IO.puts("    #{dest_name} (#{format_size(File.stat!(built).size)})")
    end
  end

  defp download_fflate(output_dir) do
    IO.puts("    Downloading fflate@0.8.2...")
    dest = Path.join(output_dir, "fflate.min.js")
    download_file!(@fflate_url, dest)
    IO.puts("    fflate.min.js (#{format_size(File.stat!(dest).size)})")
  end

  defp download_delta_lst(output_dir) do
    IO.puts("    Downloading delta.lst (Valve SDK)...")
    dest = Path.join(output_dir, "delta.lst")
    download_file!(@delta_lst_url, dest)
    IO.puts("    delta.lst (#{format_size(File.stat!(dest).size)})")
  end

  defp copy_game_data(game_data_dir, output_dir) do
    src = Path.join(game_data_dir, "valve.zip")

    unless File.exists?(src) do
      raise "valve.zip not found in #{game_data_dir} — game data download may have failed"
    end

    File.cp!(src, Path.join(output_dir, "valve.zip"))
    IO.puts("    valve.zip (#{format_size(File.stat!(src).size)})")
  end

  defp write_clean_shell!(output_dir) do
    html = ~S"""
    <!doctype html>
    <html lang="en-us">
    <head>
    <meta charset="utf-8">
    <title>Half-Life: Uplink</title>
    <style>
    *{margin:0;padding:0;box-sizing:border-box}
    body{background-color:#000;color:#e0e0e0;font-family:Arial,sans-serif;overflow:hidden}
    canvas{width:100vw;height:100vh;position:fixed;top:0;left:0;outline:0}
    #loading{position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);text-align:center;z-index:10}
    .spinner{height:50px;width:50px;margin:0 auto;animation:rotation .8s linear infinite;
    border-left:10px solid #222;border-right:10px solid #222;border-bottom:10px solid #222;
    border-top:10px solid #ff8c00;border-radius:100%}
    @keyframes rotation{from{transform:rotate(0)}to{transform:rotate(360deg)}}
    #status{margin-top:12px;font-size:14px;color:#999}
    #title{margin-bottom:16px;font-size:18px;color:#ff8c00;font-weight:bold}
    progress{width:200px;margin-top:8px;accent-color:#ff8c00}
    </style>
    </head>
    <body>
    <div id="loading">
    <div class="spinner"></div>
    <p id="title">Half-Life: Uplink</p>
    <div id="status">Downloading game data...</div>
    <progress hidden id="progress" max="100" value="0"></progress>
    </div>
    <canvas id="canvas" oncontextmenu="event.preventDefault()" tabindex="-1"></canvas>
    <script src="fflate.min.js"></script>
    <script src="raw.js"></script>
    <script>
    (function(){
      var statusEl=document.getElementById("status");
      var progressEl=document.getElementById("progress");
      var loadingEl=document.getElementById("loading");
      var canvasEl=document.getElementById("canvas");

      function setStatus(msg){statusEl.textContent=msg;}

      async function main(){
        try{
          // Fetch game data ZIP with progress
          setStatus("Downloading game data...");
          var resp=await fetch("valve.zip");
          if(!resp.ok)throw new Error("Failed to download valve.zip: "+resp.status);

          var contentLength=+resp.headers.get("Content-Length");
          var reader=resp.body.getReader();
          var chunks=[];
          var received=0;

          if(contentLength){
            progressEl.hidden=false;
            progressEl.max=contentLength;
          }

          while(true){
            var result=await reader.read();
            if(result.done)break;
            chunks.push(result.value);
            received+=result.value.length;
            if(contentLength){
              progressEl.value=received;
              var pct=Math.round(received/contentLength*100);
              setStatus("Downloading game data... "+pct+"%");
            }
          }

          // Combine chunks
          var zipData=new Uint8Array(received);
          var offset=0;
          for(var i=0;i<chunks.length;i++){
            zipData.set(chunks[i],offset);
            offset+=chunks[i].length;
          }

          // Decompress ZIP
          setStatus("Extracting game data...");
          progressEl.hidden=true;
          var files=fflate.unzipSync(zipData);

          // Fetch extras.pk3 and delta.lst (missing from Uplink demo, required by Xash3D)
          setStatus("Loading engine assets...");
          var extrasResp=await fetch("extras.pk3");
          var extrasData=new Uint8Array(await extrasResp.arrayBuffer());
          var deltaResp=await fetch("delta.lst");
          var deltaData=new Uint8Array(await deltaResp.arrayBuffer());

          // Start engine
          setStatus("Starting engine...");
          Xash3D({
            arguments:["-windowed","-ref","webgl2"],
            canvas:canvasEl,
            dynamicLibraries:[
              "filesystem_stdio.wasm",
              "libref_webgl2.wasm",
              "libmenu.wasm",
              "dlls/hl_emscripten_wasm32.wasm",
              "cl_dlls/client_emscripten_wasm32.wasm"
            ],
            onRuntimeInitialized:function(){
              // Write game files to virtual filesystem under /rodir/valve/
              // The ZIP contains valve directory contents (no valve/ prefix)
              this.FS.mkdirTree("/rodir/valve");
              var keys=Object.keys(files);
              for(var i=0;i<keys.length;i++){
                var k=keys[i];
                if(files[k].length===0)continue; // skip directories
                var path="/rodir/valve/"+k;
                var dir=path.split("/").slice(0,-1).join("/");
                this.FS.mkdirTree(dir);
                this.FS.writeFile(path,files[k]);
              }
              // Write extras.pk3 and delta.lst (network encoding config, required by engine)
              this.FS.writeFile("/rodir/valve/extras.pk3",extrasData);
              this.FS.writeFile("/rodir/valve/delta.lst",deltaData);
              // Override liblist.gam — original Uplink demo lacks startmap/trainmap
              // which causes engine to default to c0a0.bsp (retail HL map, not in demo)
              this.FS.writeFile("/rodir/valve/liblist.gam",
                "game \"Half-Life\"\nstartmap \"hldemo1\"\ntrainmap \"t0a0\"\n"+
                "gamedll \"dlls/hl.dll\"\n");
              // Uplink's valve.rc has "//exec default.cfg" commented out (the
              // 1999 engine ran it itself), so Xash3D falls back to its own
              // built-in binds: no WASD, CTRL fires, and no key at all for
              // +use or +duck. valve.rc runs autoexec.cfg, so load the game's
              // own default.cfg there: WASD/arrows, ENTER/MOUSE1 +attack,
              // TAB +use, SPACE +jump, CTRL +duck (the touch pad relies on it).
              this.FS.writeFile("/rodir/valve/autoexec.cfg","exec default.cfg\n");
              // Set up directories
              this.FS.chdir("/rodir");
              this.FS.mkdir("/rwdir");
            },
            locateFile:function(p){
              // Map engine-requested library names to our local filenames
              var fileMap={
                "xash.wasm":"xash.wasm",
                "filesystem_stdio.wasm":"filesystem_stdio.wasm",
                "libref_webgl2.wasm":"libref_webgl2.wasm",
                "libmenu.wasm":"libmenu.wasm",
                "dlls/hl_emscripten_wasm32.wasm":"hl_emscripten_wasm32.wasm",
                "cl_dlls/client_emscripten_wasm32.wasm":"client_emscripten_wasm32.wasm"
              };
              return fileMap[p]||p;
            },
            setStatus:function(e){
              if(!e){loadingEl.style.display="none";canvasEl.focus();}
              else{setStatus(e);}
            },
            print:function(){console.log(Array.prototype.slice.call(arguments).join(" "));},
            printErr:function(){console.warn(Array.prototype.slice.call(arguments).join(" "));}
          });
        }catch(err){
          setStatus("Error: "+err.message);
          console.error(err);
        }
      }

      main();
    })();
    </script>
    </body>
    </html>
    """

    File.write!(Path.join(output_dir, "index.html"), html)
  end

  defp check_prerequisites!(commands) do
    for cmd <- commands do
      unless System.find_executable(cmd) do
        raise "Required command '#{cmd}' not found in PATH"
      end
    end
  end

  defp download_file!(url, dest) do
    case System.cmd("curl", ["-fsSL", "-o", dest, "--retry", "3", "--retry-all-errors", url],
           stderr_to_stdout: true
         ) do
      {_output, 0} -> :ok
      {output, code} -> raise "Download failed (exit #{code}): #{url}\n#{output}"
    end
  end

  defp cmd!(command, args, opts \\ []) do
    case System.cmd(command, args, [stderr_to_stdout: true] ++ opts) do
      {_output, 0} -> :ok
      {output, code} -> raise "#{command} failed (exit #{code}):\n#{output}"
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
