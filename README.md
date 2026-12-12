# retro-wasm-builder

A reproducible build pipeline that compiles classic game engines to
**WebAssembly** and packages each game with its freeware/shareware data so it
runs straight in a browser tab. Thirteen titles across seven engines, plus a
DOS PC (FreeDOS on v86) —
all open source or legally distributable demos — bundled by a single
`mix arcade.build`.

```
mix arcade.build
   ↓
priv/static/arcade/
   ├── doom_shareware/      → http://localhost:4001/doom_shareware/
   ├── freedoom1/           → http://localhost:4001/freedoom1/
   ├── ...                    (13 self-contained game directories)
   └── scummvm/             → http://localhost:4001/scummvm/#-p /data/games/bass/ sky
```

---

## Why does this exist?

There are scattered Emscripten ports of each old engine, but no single place
that compiles them, fetches the right data, and produces a uniform "drop into
a web server" layout. This repo is that place. The Elixir-based build is just
glue around upstream CMake/Make projects — no patches to engines, no forks —
so anyone with an Emscripten SDK can reproduce the entire set of WASM
binaries from source.

**Built assets are never committed.** Run `make build` and they appear under
`priv/static/arcade/`. Clone, build, play.

---

## Quick start

Prerequisites (macOS shown — `apt` package names are similar on Linux):

```bash
brew install emscripten cmake p7zip
# Linux: apt install emscripten cmake p7zip-full
```

Elixir 1.17+ on OTP 27+ (use `asdf` with the included `.tool-versions`, or
install however you prefer).

Then:

```bash
make setup        # mix deps.get + compile
make build        # build everything (~10-15 min, ~500 MB on disk when done)
make serve        # static server with cross-origin isolation, port 4001
```

Open `http://localhost:4001/doom_shareware/` (or any other game id).

### Build only what you need

```bash
make build.halflife    # fastest (~1 min: pre-built engine from npm, game DLLs compiled)
make build.doom        # 7 titles, ~5 min
make build.quake       # Quake shareware (Qwasm) + LibreQuake (FTEQW, ~214 MB data)
make build.quake2
make build.wolf3d
make build.scummvm     # 6 adventures, slowest build (compiles ScummVM from source)
make build.dos         # the DOS Prompt: FreeDOS 1.4 on v86 (needs nasm, mtools, docker)
make build.reactos     # the ReactOS PC: ReactOS 0.4.16 on v86 (needs xorriso, mtools, node, docker)
make build.kolibrios   # the KolibriOS PC: KolibriOS's floppy on v86 (needs p7zip, mtools, docker)
make build.riscos      # the RISC OS PC: RISC OS 5 on RPCEmu-WASM (installs emsdk 3.1.25 + Qt 6.5.3 wasm in tmp/riscos)
make build.atarist     # the Atari ST PC: EmuTOS on EstyJS, a floppy per program (needs mtools)
make build.dsl         # the DSL PC: Damn Small Linux 4.11 RC2's CD, as published, on v86
make build.pdp11       # the PDP-11 PC: Unix V5 and 2.11BSD on Paul Nankervis's emulator (needs zstd)
```

`make help` lists every target.

---

## The catalog

The build downloads game data from public sources at build time. The titles'
terms differ, and not every one grants redistribution: see [Legal](#legal).

### DOOM family — engine: Dwasm (PrBoom+ → WASM)

| ID                 | Title                              | Year | Status                       |
|--------------------|------------------------------------|------|------------------------------|
| `doom_shareware`   | DOOM — Knee-Deep in the Dead       | 1993 | id Software shareware episode |
| `freedoom1`        | Freedoom: Phase 1                  | —    | FOSS (BSD), DOOM-compatible IWAD |
| `freedoom2`        | Freedoom: Phase 2                  | —    | FOSS (BSD), DOOM II-compatible IWAD |
| `freedm`           | FreeDM                             | —    | FOSS (BSD), deathmatch IWAD  |
| `chex_quest`       | Chex Quest                         | 1996 | Freeware (Ralston Foods promo, cleared by authors) |
| `hacx`             | HacX: Twitch 'n Kill               | 1997 | Released as freeware by Banjo Software |
| `rekkr`            | REKKR                              | 2018 | Free, CC BY-NC 4.0 (Revae)   |

All seven share a single Dwasm engine binary; only the IWADs differ.

### Quake family — engines: Qwasm (id WinQuake/GLQuake 1.09 → WASM) and FTEQW

| ID                | Title                                | Year | Status |
|-------------------|--------------------------------------|------|--------|
| `quake_shareware` | Quake — Dimension of the Doomed (E1) | 1996 | id Software shareware episode |
| `librequake`      | LibreQuake                           | —    | FOSS (GPL), Quake-compatible PAK |

Quake shareware runs on Qwasm, which keeps the vanilla engine's limits (BSP29
only, 8192 leafs, 256 models, 600 edicts). LibreQuake v0.09 targets
limit-removing ports — several of its maps are past those limits — so it runs
on FTEQW's web build, which fetches the game's files (paks, configs and its
OGG soundtrack) beside the page. The page also executes `rhc_web.cfg`, which
binds the arrows to walk/turn and CTRL to fire, like Qwasm's own config.

### Quake II — engine: Qwasm2 (Yamagi Quake II → WASM)

| ID                 | Title             | Year | Status |
|--------------------|-------------------|------|--------|
| `quake2_shareware` | Quake II demo     | 1997 | id Software public demo (`q2-314-demo-x86.exe`) |

Side modules (renderers + game logic) ship as separate `.wasm` blobs:
`ref_soft.wasm`, `ref_gl1.wasm`, `ref_gles3.wasm`, `game_baseq2.wasm`.

### Wolfenstein 3D — engine: ECWolf-JS

| ID               | Title                          | Year | Status |
|------------------|--------------------------------|------|--------|
| `wolfenstein_3d` | Wolfenstein 3D — Escape from Castle Wolfenstein | 1992 | id Software / Apogee shareware episode |

### Half-Life — engine: Xash3D-FWGS (pre-built npm engine; hlsdk compiled)

| ID                | Title                | Year | Status |
|-------------------|----------------------|------|--------|
| `halflife_uplink` | Half-Life: Uplink    | 1999 | Valve public demo |

The Xash3D engine itself is GPL-3 (FWGS fork). The `delta.lst` network
encoding file is pulled from Valve's public Half-Life SDK on GitHub because
the 1999 Uplink demo predates its addition.

### ScummVM adventures — engine: ScummVM (shared, with per-game plugins)

All six were commercial point-and-click adventures whose rights holders
later released them as freeware. The ScummVM engine itself is GPL-2.

| ID                  | Title                                   | Year | Original studio                  | Freeware since |
|---------------------|-----------------------------------------|------|----------------------------------|----------------|
| `scummvm_bass`      | Beneath a Steel Sky                     | 1994 | Revolution Software              | 2003           |
| `scummvm_drascula`  | Drascula: The Vampire Strikes Back      | 1996 | Alcachofa Soft                   | 2007           |
| `scummvm_dreamweb`  | Dreamweb                                | 1994 | Creative Reality / Empire        | 2012           |
| `scummvm_fotaq`     | Flight of the Amazon Queen              | 1995 | Interactive Binary Illusions     | 2004           |
| `scummvm_lure`      | Lure of the Temptress                   | 1992 | Revolution Software              | 2003           |
| `scummvm_soltys`    | Soltys                                  | 1995 | Laboratorium Komputerowe Avalon  | 2007           |

ScummVM games share one `scummvm.wasm` binary plus on-demand plugins
(`plugins/sky.wasm`, `plugins/queen.wasm`, etc) loaded via an HTTP virtual
filesystem.

### DOS Prompt — FreeDOS 1.4 on v86

| ID        | What                                                              |
|-----------|-------------------------------------------------------------------|
| `freedos` | A PC booting FreeDOS 1.4 from its own hard disk: 153 FreeDOS packages (system, Unix tools, archivers, editors, OpenGEM, 21 games, 14 languages incl. Free Pascal and DJGPP) |

Not a game engine but a PC: [v86](https://github.com/copy/v86) (BSD-2, from
npm, pinned by integrity) emulates an x86 with SeaBIOS (LGPL-3, **built here
from source** in an x86 Debian container), and boots a hard disk this build
writes entirely by script — no DOS runs to make it:

- the packages (`Dos.Packages`, each pinned by SHA-256) are laid on C: by
  FreeDOS 1.4's own installer table (`fdnpkg.cfg`, `Dos.Install`); our
  launchers are a small `.COM` (`priv/dos/LAUNCH.ASM`) so redirection works;
- FreeDOS's boot code is assembled from its sources with nasm (FDISK's MBR,
  the kernel's FAT32 boot sector) and written the way FreeDOS `SYS` does;
- the image is split into 256 KiB zstd parts in a folder named by its hash
  (`disk-<sha8>/`), fetched on demand by the browser; the same inputs give the
  same image;
- every package's source zip, DJGPP's own source archives (the nine DJGPP
  packages ship none; each proven by binary hash, `Dos.Sources`) and SeaBIOS's
  source go to `freedos/source/`, with an index; `licenses/freedos.txt` lists
  every package with its own licence terms (generated, `Dos.Licenses`).

Packages that do not run in v86 are left off with the reason
(`Dos.Packages.excluded/0`): garbled VESA graphics (copy/v86#1414), v86's
`#GP handler` gap, two that stop at start.

Tests: `make test` covers the pure parts; `make test.dos.boot` boots the
shipped parts in Node — a clean boot, then every `test/dos/runtests/*.bat`
script from a test disk (D:), its results read on COM1 (14 languages compile a
hello; tools and archivers give known results). `scripts/dos_shots.mjs`
photographs every graphical program; `make measure.dos` times it over a
slow, far link (250 ms, 200 KB/s: the worst case seen from the Americas).

### ReactOS PC — ReactOS 0.4.16 on v86

| ID        | What                                                              |
|-----------|-------------------------------------------------------------------|
| `reactos` | A PC running ReactOS 0.4.16 (GPL-2), a free system for Windows programs, opening at its desktop: its games, accessories, system tools and screen savers, nothing added |

The same engine, SeaBIOS and disk parts as the DOS Prompt (`Pc.Engine`,
`Pc.Seabios`, `Pc.Chunks`, `Pc.Page`), with a disk that ReactOS's own Setup
writes, unattended, in v86 — the path the v86 maintainers use for their demo
(an installed disk plus a saved state; booting the CD each visit would take
minutes):

- the official boot CD (pinned by SHA-256, `Reactos.Release`) is remastered
  with `xorriso`, replaying its El Torito record: ReactOS's unattended setup
  file (`priv/reactos/unattend.inf`, as ReactOS's own test CD uses), its boot
  menu starting Setup, and a one-time script (`RHCSTATE.CMD`);
- `scripts/reactos_install.mjs` runs Setup in Node on an empty 1 GiB disk
  (about two and a half minutes): text mode, the graphical stage, the first
  logon, whose command signals on COM2; the installed boot menu is set to
  ReactOS without its kernel debugger (`Reactos.Setup`); a run that hangs at
  the loader is tried again;
- `scripts/reactos_state.mjs` boots it once and saves the emulator's state at
  the desktop, after v86's own state builder
  (`tools/docker/debian/build-state-raw-disk.js`): the disk is async, so the
  state holds only the blocks written since boot and the parts the page
  serves stay the installed image; the state is named by the disk and the
  engine version, so it never meets another disk or engine;
- the page restores it (`initial_state`), locks the mouse to the screen on a
  click (v86 reads it relative; ReactOS has no free absolute driver), and has
  a Ctrl+Alt+Del button; ReactOS's source zip and SeaBIOS's go to
  `reactos/source/`; `licenses/reactos.txt` is `games/reactos.txt` + v86 +
  SeaBIOS.

`scripts/reactos_shots.mjs` (with `make serve`) opens every program of
`priv/reactos/programs.json` from the Run box and photographs it — the app's
catalogue and `make reactos.shots` there read the same list. ReactOS has no
sound in v86 (copy/v86#1007: no driver for its ISA Sound Blaster).

### KolibriOS PC — KolibriOS on v86

| ID          | What                                                              |
|-------------|-------------------------------------------------------------------|
| `kolibrios` | A PC booting KolibriOS (GPL-2) from its official 1.44 MB floppy: a desktop, games, demos, accessories and system tools, nothing added |

The same engine and SeaBIOS as the other PCs, and the path v86's own
`kolibrios` profile takes: the floppy, booted every time (its settings screen
waits five seconds; the desktop is up in about fifteen), no install and no
saved state.

- the project's English build (pinned by SHA-256, `Kolibrios.Release`) is
  unpacked and checked; `Kolibrios.Floppy` takes off it the few files whose
  redistribution no licence in the source shows (each named, with its reason,
  in `licenses/kolibrios.txt`) and the settings lines pointing at them —
  with mtools, keeping every date, so the same floppy comes out every build;
- the floppy is served as `kolibri-<sha8>.img`; the source of the same commit
  (from the project's official GitHub mirror: its Gitea refuses scripted
  downloads) and SeaBIOS's go to `kolibrios/source/`;
- the page boots it (`fda`), locks the mouse on a click and sends
  Ctrl+Alt+Del (KolibriOS's process list); it is ready once the screen turns
  graphical.

`scripts/kolibrios_shots.mjs` (with `make serve`) opens every program of
`priv/kolibrios/programs.json` from RUN (Win+R, docs/Hot_Keys.txt), closes
RUN (Alt+Tab, Alt+F4, each key held: @TASKBAR polls them) and photographs it;
`--jobs` boots several PCs side by side. KolibriOS has sound in v86: its
SOUND.SYS finds the Sound Blaster 16 (the report notes which programs played).

### RISC OS PC — RISC OS 5.30 on RPCEmu-WASM

| ID       | What                                                              |
|----------|-------------------------------------------------------------------|
| `riscos` | An Acorn Risc PC running RISC OS 5.30 (RISC OS Open, Apache 2.0) from its ROM, with RISC OS Open's HardDisc4 as its disc: Draw, Paint, Edit, Maestro, games |

Not v86: RPCEmu-WASM (GMH-Code's WebAssembly port of RPCEmu, GPL-2+), built
as its README says — Emscripten 3.1.25 (emsdk) and Qt 6.5.3 for WebAssembly,
multi-threaded (aqtinstall), both cached in `tmp/riscos/toolchain`:

- RISC OS Open's 5.30 ROM (softload) and HardDisc4, pinned by SHA-256
  (`Riscos.Release`), go into the emulator's packed data: the ROM as
  `roms/riscos`, HardDisc4 as its HostFS disc, unpacked by
  `scripts/riscos_hostfs.py` (the zip's Acorn extra field gives each file's
  RISC OS type, which HostFS keeps as a `,ttt` name). Files whose
  redistribution nothing shows are left out (`Release.excluded/0`, named in
  the licence file). Sound is switched on in `rpc.cfg`.
- Emscripten's packer drops empty folders, and RISC OS's !Boot looks for some:
  the page makes them again before RPCEmu starts (`machine.json`'s
  `empty_dirs`).
- Multi-threaded WebAssembly needs cross-origin isolation, which the static
  host does not send: coi-serviceworker (MIT) gives it, reloading the page
  once the first time.
- Qt is linked statically, its modules under their GPL-2 option: Qt's own
  source tarballs of qtbase, qtmultimedia and qtsvg ship in `riscos/source/`
  with RPCEmu's.

`scripts/riscos_shots.mjs` (with `make serve`) opens every program of
`priv/riscos/programs.json` from the command line (F12, `Filer_Run …`) and
clicks the icon it adds to the icon bar. RPCEmu polls its keyboard and mouse:
every key and click is held a moment.

### Atari ST PC — EmuTOS 1.4 on EstyJS

| ID        | What                                                              |
|-----------|-------------------------------------------------------------------|
| `atarist` | An Atari ST running EmuTOS 1.4 (GPL-2) on EstyJS (GPL-2+), with free games and demos, each on a floppy of its own |

EstyJS is plain JavaScript: its emulator scripts and the EmuTOS ROM it ships
(checked to be EmuTOS 1.4's own 256k US image) are copied unmodified; the
page is ours. EstyJS has floppies only and 1 MB of memory.

- Each program (`Atarist.Release.programs/0`) comes from its author's own
  download, pinned by SHA-256, with the sentence of the author's terms that
  lets anyone share it; it goes on a 720 KB floppy of its own, in the AUTO
  folder TOS runs at boot (mtools, with a fixed serial and clock, so the same
  disks come out every build). An author's whole disk is copied as it is.
- The page lists the disks in its toolbar; choosing one reloads it with
  `?disk=`, so a fresh ST boots the program. Sound is off until its button.
- EmuTOS's source, EstyJS's, and the AGPL demos' own sources go to
  `atarist/source/`.

`scripts/atarist_shots.mjs` (with `make serve`) photographs each program as
its disk boots; the app's catalogue (`priv/atarist/programs.json`) is the
same list.

### DSL PC — Damn Small Linux 4.11 RC2 on v86

| ID    | What                                                              |
|-------|-------------------------------------------------------------------|
| `dsl` | Damn Small Linux 4.11 RC2 (GPL-2), its CD booted as published on v86, as v86's own `dsl` profile does |

- The CD ships byte for byte, closed Atheros module (`ath_hal.o`, terms
  quoted in the licence file) and half-minute boot prompt included.
- v86 reads the CD by byte range (`async: true`): the static host's nginx
  answers ranges, `make serve` does too, and `mix arcade.compress` skips
  `.iso` (a range of a gzip copy would be the wrong bytes).
- `dsl/source/` holds the kernel source the
  project publishes and its written offer for the other GPL sources.

`scripts/dsl_shots.mjs` (with `make serve`) opens each program of
`priv/dsl/programs.json` from an aterm (the menu's own command) and
photographs it; the app's catalogue is the same list.

### PDP-11 PC — Unix V5 and 2.11BSD on Paul Nankervis's PDP-11/70 emulator

| ID      | What                                                              |
|---------|-------------------------------------------------------------------|
| `pdp11` | A PDP-11/70 in JavaScript booting Unix V5 (1974) or 2.11BSD, logged in as root |

- The emulator's six scripts and two of its author's disks (RK0 Unix V5, RP1
  2.11BSD) come from his repository at one commit, pinned by SHA-256, copied
  unmodified; DEC's systems in the same repository (RT-11, RSX, RSTS/E,
  XXDP, ULTRIX-11) and its root-only 2.9BSD disk are not shipped.
- The disks sit in `pdp11/media/` under the emulator's own names and are read
  by byte range (`.dsk` is never gzipped).
- The page picks the system (`?system=bsd211|v5`), answers the boot loader's
  and the system's prompts (`boot rp1`, `unix`, `root`) through the console's
  own paste handler, and resolves `window.rhcPdp11.ready` at the `#` prompt.

`scripts/pdp11_shots.mjs` (with `make serve`) runs every program of
`priv/pdp11/programs.json` on the real PC, one PC per system, photographs it
and proves its quit keys bring the shell back.

---

## How it works

A high-level look at the pipeline (more detail in
[`docs/arcade-build.md`](docs/arcade-build.md)):

```
mix arcade.build
  │
  ├── BuildDoomEngine    ─ clones Dwasm + GL4ES, builds with emcmake/cmake
  ├── BuildQuakeEngine   ─ clones Qwasm,  builds with emmake
  ├── BuildFteEngine     ─ clones FTEQW (pinned), builds its web target; packages LibreQuake
  ├── BuildQuake2Engine  ─ clones Qwasm2, builds serially (avoid Makefile race)
  ├── BuildWolf3dEngine  ─ clones ECWolf-JS, engine + data linked together
  ├── BuildXashEngine    ─ downloads xash3d-fwgs from npm, compiles hlsdk-portable
  ├── BuildScummvmEngine ─ clones ScummVM, runs dists/emscripten/build.sh
  │
  ├── GameData modules   ─ download IWADs/PAKs/game folders from official sources
  │                        (libsdl.org, GitHub, Internet Archive, dosgamesarchive,
  │                         Quake[2]OfficialArchive, drnostromo.com, …)
  │
  └── BuildGame          ─ packages each DOOM/Quake game with file_packager.py
                           (engine artifacts + game-specific data → game.data)
```

Each engine family has a different packaging strategy — DOOM and Quake share
one engine binary across multiple games; Quake II, Wolf3D and Xash3D link
the data into the build; ScummVM serves the data over a per-directory
`index.json` HTTP filesystem. See the doc for the full breakdown.

---

## Running the games

After `make build`, serve `priv/static/arcade/` as a static directory:

```bash
make serve        # → http://localhost:4001/
```

`scripts/serve.py` sets the cross-origin isolation headers
(`Cross-Origin-Opener-Policy: same-origin` + `Cross-Origin-Embedder-Policy:
require-corp`) that the DOOM and Quake builds need for `SharedArrayBuffer` /
pthreads. Any static server with those headers works.

- **DOOM, Quake**: need COOP/COEP headers (use `make serve`, not bare `python3 -m http.server`)
- **Quake II, Wolf3D, ScummVM, Half-Life**: any static server is fine

Each game's URL is `/<game_id>/`. ScummVM uses URL-fragment arguments to pick
which game to launch:

```
http://localhost:4001/scummvm/#-p /data/games/bass/ sky
http://localhost:4001/scummvm/#-p /data/games/lure/ lure
```

---

## Hosting the games elsewhere

The output is plain static files. Drop `priv/static/arcade/` behind any
web server (nginx, Caddy, S3+CloudFront, GitHub Pages) and the games run.
Two operational notes:

1. **COOP/COEP** must be served for DOOM/Quake. Nginx snippet:

   ```nginx
   location /arcade/ {
     add_header Cross-Origin-Opener-Policy "same-origin" always;
     add_header Cross-Origin-Embedder-Policy "require-corp" always;
     add_header Cross-Origin-Resource-Policy "same-origin" always;
   }
   ```

2. **Compression pays.** The `.wasm` and `.data` files compress well with
   gzip/brotli. A fully-built tree is ~500 MB on disk but ~120-150 MB over
   the wire after compression.

---

## Built assets stay local

This repo never ships compiled binaries. `priv/static/arcade/` is in
`.gitignore`. The reasons:

- Reproducible from source — the build is the source of truth.
- No multi-GB Git LFS bills.
- Every release of an upstream engine (PrBoom+, ScummVM, Xash3D, …) can be
  picked up just by re-running `mix arcade.build`.

If you want to publish binaries, do it through a release artifact, CDN, or
container image — anything but Git history.

---

## Tech stack

- **Elixir 1.17+ / OTP 27+** — build orchestration, no runtime dependencies on the games
- **Emscripten** — `emcc`, `emcmake`, `emmake`, `file_packager.py`
- **CMake**, **GNU Make**, **gcc/clang** — native build of `prboomx.wad`
- **Python 3** — Emscripten's `file_packager.py`
- **p7zip**, **curl**, **unzip**, **tar** — game-data extraction
- **Jason** — only Elixir Hex dependency (used to generate ScummVM's
  `index.json` HTTPFS manifests)

---

## Credits & upstream projects

This repo doesn't author any of the engines — it only orchestrates their
builds. All credit for the WASM porting work belongs upstream:

- [PrBoom+](https://github.com/coelckers/prboom-plus) — original DOOM port
- [Dwasm](https://github.com/GMH-Code/Dwasm) — PrBoom+ → WebAssembly
- [QuakeSpasm](https://github.com/sezero/quakespasm) — Quake source port
- [Qwasm](https://github.com/GMH-Code/Qwasm) — WinQuake/GLQuake → WebAssembly
- [FTEQW](https://github.com/fte-team/fteqw) — limit-removing Quake engine with a web target
- [Yamagi Quake II](https://github.com/yquake2/yquake2) — Quake II source port
- [Qwasm2](https://github.com/GMH-Code/Qwasm2) — Yamagi Quake II → WebAssembly
- [ECWolf](https://maniacsvault.net/ecwolf/) — modern Wolfenstein 3D source port
- [ecwolf-js](https://github.com/54ac/ecwolf-js) — ECWolf → WebAssembly, by 54ac
- [Xash3D-FWGS](https://github.com/FWGS/xash3d-fwgs) — Half-Life-compatible engine
- [hlsdk-portable](https://github.com/FWGS/hlsdk-portable) — portable Half-Life SDK
- [ScummVM](https://github.com/scummvm/scummvm) — adventure-game engine
- [GL4ES](https://github.com/ptitSeb/gl4es) — OpenGL → GLES translation layer
- [fflate](https://github.com/101arrowz/fflate) — small ZIP decompression in JS
- [Freedoom](https://freedoom.github.io/), [LibreQuake](https://github.com/lavenderdotpet/LibreQuake) — FOSS asset replacements
- [HacX](http://www.drnostromo.com/hacx/) and REKKR (by Revae) — DOOM total conversions

Massive thanks to **Greg Hardham (GMH-Code)** in particular, whose
Dwasm / Qwasm / Qwasm2 work covers most of the catalog.

---

## Legal

The game data the builder downloads is not all under the same terms, and
not all of it is free to redistribute. Each title's own terms, quoted from
its primary sources, are in `priv/licenses/games/` once it has been checked.

- **Free licences:** Freedoom, FreeDM (BSD), LibreQuake (BSD + GPL).
- **Freeware by its authors:** HacX (its HACX.TXT), REKKR (CC BY-NC 4.0),
  the six ScummVM adventures (the ScummVM freeware licence in their readmes).
  Chex Quest has no written licence: it was a free cereal-box premium its
  makers called freeware.
- **Shareware:** DOOM E1 (id's licence lets anyone give copies away, and John
  Carmack called the shareware wad freely distributable in 1999). The Quake
  E1 and Quake II demo licences allow distributing the original archive as a
  whole, not extracted files; Wolfenstein 3D's notes (READ1ST.TXT) invite
  sharing it but ask that it not be given away altered or as part of another
  system. The builder extracts the data files from those archives.
- **No redistribution grant:** Half-Life: Uplink. Its 1999 end-user licence
  (inside `hluplink.exe`) grants personal use of one copy only.

Engines are FOSS (BSD / GPL / LGPL / MPL depending on the upstream — see
each project's repo for terms).

If you operate a public deployment and a rights holder ever objects to a
specific title, removing it is as simple as deleting the entry from
`build.ex` and re-running the build.

---

## License

The Elixir code in this repository (build orchestration, download modules,
HTML shells written here) is released under the MIT License — see
[LICENSE](LICENSE).

Engines and game data retain their respective upstream licenses.

---

## Contributing

Adding a new game is mechanical:

1. Add a downloader module in `lib/mix/tasks/arcade/game_data/new_game.ex`
2. Register it in `lib/mix/tasks/arcade/build.ex` under the matching engine list
3. Run `mix arcade.build --only <family>` to verify

The pattern follows the existing modules closely — pick one whose data
source resembles yours (gzip-wrapped WAD, GitHub release ZIP, 7z self-extracting
exe, npm tarball) and adapt.
