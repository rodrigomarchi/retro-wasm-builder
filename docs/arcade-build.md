# Arcade Build Guide

## Overview

This project builds 13 classic games (7 DOOM-engine, 2 Quake-engine, Quake II,
Wolfenstein 3D, Half-Life: Uplink, 6 ScummVM adventures) as WebAssembly artifacts
that run in any modern browser. Each game ends up in its own directory under
`priv/static/arcade/{game_id}/`, typically containing:

```
index.html   — HTML shell (~5 KB)
index.js     — Emscripten glue + data loader (~200 KB)
index.wasm   — Compiled engine (~1-3 MB)
game.data    — Game data (WADs/PAKs) (~5-190 MB)
index.data   — DOOM only: Dwasm's own package (first-run settings, a few KB)
```

Half-Life and ScummVM follow slightly different layouts (multiple side modules,
HTTP virtual filesystem) — see the per-engine notes below.

**Built assets are never committed.** `priv/static/arcade/` is gitignored.
Anyone who wants to play must clone this repo and run the build locally.

## Prerequisites

- Emscripten SDK (`emcc`, `emcmake` in PATH)
- CMake >= 3.10
- Git, Make, gcc/clang (native build for `prboomx.wad`)
- Python 3 (Emscripten's `file_packager.py`)
- p7zip (`7z` — Quake shareware extraction)
- curl, unzip, tar

```bash
brew install emscripten cmake p7zip   # macOS
```

If `emcc` isn't on your PATH, source the SDK env file first:

```bash
source <emsdk>/emsdk_env.sh
```

## Building

Convenience targets in the `Makefile`:

```bash
make setup             # mix deps.get + mix compile
make build             # everything (~10-15 min)
make build.doom        # only DOOM-engine games
make build.quake       # only Quake I games
make build.quake2      # only Quake II
make build.wolf3d      # only Wolfenstein 3D
make build.halflife    # only Half-Life: Uplink (no compilation, pre-built WASM)
make build.scummvm     # only ScummVM adventures
make build.skip-engines  # re-package games reusing existing engine binaries
```

Or directly via mix:

```bash
mix arcade.build                    # everything
mix arcade.build --only doom        # one family
mix arcade.build --skip-engines     # only download data + package
```

## Running locally

Built assets are static — serve `priv/static/arcade/` over HTTP and open
`http://localhost:<port>/<game_id>/` in a browser.

DOOM and Quake builds use `SharedArrayBuffer` (Emscripten pthreads), so the
server **must** send cross-origin isolation headers:

```
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

`scripts/serve.py` (or `make serve`) does this — port 4001 by default.

```bash
make serve
# → http://localhost:4001/doom_shareware/
```

The other engines (Quake II, Wolf3D, ScummVM, Half-Life) are single-threaded
and run under any plain static server.

## Build architecture

```
mix arcade.build (orchestrator)
  │
  ├── BuildDoomEngine     → compiles Dwasm (PrBoom+ → WASM, shared by 7 games)
  ├── BuildQuakeEngine    → compiles Qwasm (WinQuake/GLQuake 1.09 → WASM, Quake shareware)
  ├── BuildFteEngine      → compiles FTEQW's web target (LibreQuake: files fetched beside the page)
  ├── BuildQuake2Engine   → compiles Qwasm2 (Yamagi Quake II → WASM, embeds data)
  ├── BuildWolf3dEngine   → compiles ECWolf-JS (engine + data linked together)
  ├── BuildXashEngine     → Xash3D pre-built WASM from npm + hlsdk compiled + Half-Life data
  ├── BuildScummvmEngine  → compiles ScummVM with selected engine plugins
  │
  ├── GameData modules    → download WADs/PAKs from official sources
  │   ├── DoomShareware   — doom1.wad (libsdl.org)
  │   ├── Freedoom        — freedoom1.wad, freedoom2.wad (GitHub)
  │   ├── Freedm          — freedm.wad (GitHub)
  │   ├── ChexQuest       — chex.wad (Internet Archive)
  │   ├── Hacx            — hacx.wad (drnostromo.com)
  │   ├── Rekkr           — rekkrsa.wad (its author's standalone release)
  │   ├── QuakeShareware  — id1/pak0.pak (QuakeOfficialArchive)
  │   ├── LibreQuake      — id1/ paks, configs, music/*.ogg (GitHub)
  │   ├── Quake2Demo      — baseq2/pak0.pak (Quake2OfficialArchive)
  │   ├── Wolf3dShareware — *.WL1 (3D Realms)
  │   ├── HalfLifeUplink  — valve/ files (Valve mirror)
  │   └── Scummvm*        — Beneath a Steel Sky, Drascula, Dreamweb,
  │                          Flight of the Amazon Queen, Lure, Soltys
  │
  └── BuildGame           → packages each DOOM/Quake game
                            (engine + data → per-game game.data via file_packager.py)
```

## File locations

```
lib/mix/tasks/arcade/
├── build.ex                   # Orchestrator (mix arcade.build)
├── build_doom_engine.ex       # Dwasm compiler
├── build_quake_engine.ex      # Qwasm compiler
├── build_fte_engine.ex        # FTEQW compiler + packager (LibreQuake)
├── build_quake2_engine.ex     # Qwasm2 compiler (serial build, see comment in source)
├── build_wolf3d_engine.ex     # ECWolf-JS compiler
├── build_xash_engine.ex       # Xash3D (npm engine) + hlsdk compiled from source
├── build_scummvm_engine.ex    # ScummVM compiler (shared engine)
├── build_scummvm_{bass,drascula,dreamweb,fotaq,lure,soltys}.ex
├── build_game.ex              # Per-game packager (file_packager.py)
├── http_index.ex              # ScummVM HTTPFS index.json generator
└── game_data/                 # Download modules (one per data source)
```

## Game catalog

| ID                  | Game                              | Engine     | data size |
|---------------------|-----------------------------------|------------|-----------|
| `doom_shareware`    | DOOM: Knee-Deep in the Dead       | Dwasm      | ~5 MB     |
| `freedoom1`         | Freedoom: Phase 1                 | Dwasm      | ~28 MB    |
| `freedoom2`         | Freedoom: Phase 2                 | Dwasm      | ~28 MB    |
| `freedm`            | FreeDM                            | Dwasm      | ~22 MB    |
| `chex_quest`        | Chex Quest                        | Dwasm      | ~12 MB    |
| `hacx`              | HacX: Twitch 'n Kill              | Dwasm      | ~19 MB    |
| `rekkr`             | REKKR                             | Dwasm      | ~38 MB    |
| `quake_shareware`   | Quake: Dimension of the Doomed    | Qwasm      | ~18 MB    |
| `librequake`        | LibreQuake                        | FTEQW      | ~214 MB   |
| `quake2_shareware`  | Quake II demo                     | Qwasm2     | ~48 MB    |
| `wolfenstein_3d`    | Wolfenstein 3D shareware          | ECWolf-JS  | ~2 MB     |
| `halflife_uplink`   | Half-Life: Uplink demo            | Xash3D     | ~47 MB    |
| `scummvm`           | 6 adventures (shared engine)      | ScummVM    | varies    |

Total when fully built: ~500 MB on disk.

## Adding a new game

1. Add a download module in `lib/mix/tasks/arcade/game_data/new_game.ex`
2. Register it in `build.ex` under the right engine list
   (`@doom_games`, `@quake_games`, `@quake2_games`, …)
3. Run `mix arcade.build --only <family>` to verify

## Troubleshooting

**`file_packager.py not found`** — Emscripten installed via Homebrew uses a
non-standard layout. `BuildGame.find_file_packager!/0` already handles this,
but if it fails: `find $(brew --prefix) -name file_packager.py` and confirm
the file is reachable.

**`cmake_minimum_required` errors on older projects** — already mitigated via
`-DCMAKE_POLICY_VERSION_MINIMUM=3.5` in the build modules.

**Qwasm2 link fails with `is not a valid wasm file`** — race condition in the
upstream Makefile (side modules vs. final link). `BuildQuake2Engine` forces
`-j1` to avoid this; see the inline comment in `build_quake2_engine.ex`.

**Game loads in browser but stays on "Downloading..." forever** — likely
serving DOOM/Quake without cross-origin isolation headers. Use
`make serve` (or any server that sets COOP/COEP).
