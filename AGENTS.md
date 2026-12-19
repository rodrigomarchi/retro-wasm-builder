# AGENTS.md — retro-wasm-builder

Compiles classic game engines to WebAssembly and packages each game with its legally
distributable data into `priv/static/arcade/<game>/` — thirteen titles on seven engines,
plus the DOS Prompt (`freedos`: FreeDOS 1.4 on v86), the ReactOS PC (`reactos`: ReactOS 0.4.16
on v86), the KolibriOS PC (`kolibrios`: KolibriOS's floppy on v86), the RISC OS PC (`riscos`:
RISC OS 5 on RPCEmu-WASM), the Atari ST PC (`atarist`: EmuTOS on EstyJS) the DSL PC
(`dsl`: Damn Small Linux 4.11 RC2's CD on v86) and the PDP-11 PC (`pdp11`: Unix V5 and 2.11BSD
on Paul Nankervis's emulator), see README.
The Elixir code (`lib/mix/`, `mix arcade.build`) is glue around upstream CMake/Make projects:
**no patches to engines, no forks.** `README.md` has the catalog and how each engine is built.

## The gate

`make lint` (format check) and `make test` before any commit — the tests cover only the page
injections (touch pad, baked engine args, the FTEQW page — `test/mix/tasks/arcade/`), so the real proof of a change is
the build. A change to how a family builds is proven by `make build.<family>` and playing it
under `make serve` (port 4001).

## Rules

- **Built assets are never committed.** `priv/static/arcade/` is generated (~1 GB, gitignored);
  `make build` or `make build.<family>` recreates it.
- **Terms from primary sources, before any code.** A title's terms are read in full from its own
  files (licence, readme, installer EULA) and written to `priv/licenses/games/<game>.txt`; data is
  downloaded from public sources at build time, checksummed. Not every current title grants
  redistribution (README, Legal): a new one that does not is the owner's decision, never assumed.
- **Serve locally with `make serve`**, which sends COOP/COEP headers; `README.md` says DOOM and
  Quake need them. Checked 2026-10-08: `static.retrohexchat.app` sends neither header and DOOM
  runs there anyway — so the claim holds at most for some engines. Verify before relying on it.
- `.tool-versions` pins Erlang/Elixir; `emcc` (Emscripten), `cmake` and `p7zip` are required;
  the DOS family also needs `nasm`, `mtools`, `zstd`, `node` and `docker`.

## The DOS family

`make build.dos` writes `freedos/`; `make test.dos.boot` is its real proof (boots the shipped
parts in Node and runs `test/dos/runtests/*.bat`). Rules specific to it:
- **Licences are generated** for the DOS PC: `licenses/freedos.txt` = the hand-written
  `games/freedos.txt`, then `tmp/dos/freedos_packages.txt` (written by the build from each
  package's own files, `Dos.Licenses`), then `engines/v86.txt` and `engines/seabios.txt`. One
  hand-written text per package would drift from `Dos.Packages`.
- **A package is added only after its licence is read** and it is checked in v86
  (`scripts/dos_shots.mjs` for graphical programs); what does not run goes to `excluded/0`
  with the reason. Search the v86 issues before experimenting with a failure.
- **C: follows FreeDOS's own `fdnpkg.cfg`**; launchers must point at files on the drive (the
  build checks).
- **MENU is PGME with our menus** (`Dos.Menus`): one `.MNU` per catalogue category, built from
  `programs.json`, each item a `C:\RHC\MENU\<ID>.BAT` with the proven steps; FreeDOS's own
  `FD-*.MNU` (paths of a full install) are dropped. A click switches menus (PGME's default theme
  has no key for it). `PGM` is a batch: `MENU.BAT` must `CALL` it to run anything after.
- **`priv/dos/programs.json` is what the app's catalogue promises** (`RetroHexChat.Dos.Catalog`,
  in `../retro_hex_chat`, whose test compares the two): each program's category, folder, command
  and the keys that quit it. `make test.dos.programs` (with `make serve` running) starts every one
  on the real PC and proves its quit keys bring back `C:\>`; `--shots dir` also takes the pictures
  the app's `make dos.shots` turns into its catalogue's. A program that cannot be quit by keyboard
  declares how (`quit.manual`). Change a command or a quit here, prove it, then the app's sheet.

### Classic programs from outside FreeDOS (`Dos.Extras`)

Games and tools that are not FreeDOS packages (Zork, Kroz, ZZT, GW-BASIC…) come from
`Dos.Extras`: each pinned by SHA-256, laid in its own folder by an explicit `layout` (a path no
prefix maps fails the build), with the sentence of its owner's terms that grants redistribution
quoted and where it is written; `Dos.Licenses.extra_block/3` prints it into the PC's licence file.
- **Only what the owner's published terms already allow**: free licences, freeware with a written
  grant, shareware whose distribution terms allow sharing at no charge. Never ask for a permission
  the terms do not give; a title whose terms grant no redistribution stays out, with the reason.
- **Every file of the package, unmodified.** Files the archive carries that are not the owner's
  to license (Borland's `TURBO.COM` in Apogee's source trees) go to `exclude`; missing licence
  texts are added beside the program, never into its files.
- **Words matter**: Epic's terms forbid "freeware" (`kind: :no_charge`); Apogee's ask that
  "Apogee" be named. `kind` drives what the catalogue and the licence file say.
- **A series is one sheet**: `programs.json` `variants` list the other commands; each is proved.
- A command's start and quit are found on the real PC first with
  `node scripts/dos_programs_check.mjs --steps 'CMD{ENTER}' '{WAIT5000}' K C …` (one picture and
  the screen's last lines per sequence, in `tmp/dos/steps/`), then written as `demo` and `quit`.
- Compress keeps every `*.tar.gz`: a published source tarball is not a stale gzip copy.
- The PC sets `BLASTER=A220 I5 D1 H5 T6` (v86's Sound Blaster 16) and loads `TP7P5FIX` once at
  boot (Turbo Pascal 7's "Runtime error 200"; a second run turns it off). Games that read held
  keys (Sopwith, Ken's Labyrinth) are driven with `{HOLD<ms>+KEY}` in the proof.
- v86 does not implement the 16-bit FSAVE (`fpu_fsave16` is unimplemented: invalid opcode, which
  JEMM386 reports as exception 06). Open Watcom's `system()` runs it first, so a Watcom program that
  starts another (FDTUI's Run and its File Manager's Open) stops the PC; its sheet says so.
- Key bytes reach a v86 PC 30 ms apart (the page queues v86's `keyboard-code` bus messages): a
  browser sends a key's press and release almost together, and programs that read port 0x60
  themselves (DJGPP's Vim, Free Pascal's) took them as two keys (QEMU's `i8042.kbd-throttle`
  answers the same fault).
- In text mode, each row's colours run past its 14px line (hiding seams between rows when the
  screen is scaled), so the page draws each row over the next (`z-index`); otherwise the next row
  covered every `_`. Taller rows opened seams instead.
- The PC has no upper memory (JEMM386 finds none; `I=TEST` did not help): 565 KB conventional free
  and EMS without a page frame. Titles needing more stay out (`Extras.excluded/0`).
- A program whose quit is declared (`quit.manual`) is still photographed by `--shots`; the PC is
  switched on again after it.
- Apogee's shareware installers (`INSTALL.EXE` + `.SHR`) are not run: `Dos.Shr` reads the `.SHR`
  (PKWARE DCL implode, after zlib's `blast.c`) and lays the files the installer would write. The
  newer installer's `.SHR` (Monster Bash, Duke Nukem II, Hocus Pocus, Raptor) is a PKLITE'd
  self-extracting zip, laid with `{:nested_zip, ...}`. id's engine (Keen 4) needs `/NOEMS`: the PC's EMS has no page
  frame. Many Apogee games read held keys: their proof sequences use `{HOLD300+KEY}` (some screens
  of the same game read ordinary keys). Where the game's state at the proof's timing varies (Keen 4,
  Monster Bash, Duke Nukem II, Hocus Pocus), the quit is declared from what the step runs showed.
- A game needing its own SETUP first runs it from its command when the config is missing
  (`IF NOT EXIST HOCUS.SAV SETUP.EXE`); a command may `after` restore the PC (Raptor's extender
  page-faults on the resident CWSDPMI, unloaded for it and loaded after).

## The ReactOS family

`make build.reactos` writes `reactos/`. What the PCs share is `Arcade.Pc.*` (engine, SeaBIOS,
disk parts, the page template `priv/pc/index.html.eex`); a change there is proved on both PCs.
- **Follow v86's and ReactOS's own ways, not experiments.** The install is ReactOS's unattended
  setup (its test CD's `unattend.inf`); the state is v86's own state builder's method; the page's
  mouse is v86's demo's (`lock_mouse` on a click). Search the v86 issues before trying anything.
- `[GuiRunOnce]` lines go through the INF parser, which reads `%...%` as string keys: no batch
  variables (`for %d`) there. The CD is D:. Signals go to COM2 (`uart1`); COM1 is the kernel
  debugger's during Setup.
- In Node, v86's part-file disk needs a Web Worker (zstd) that Node lacks: the state script uses
  the raw image as an async disk, whose state format is the same (`src/buffer.js`).
- The page's machine (memory, VGA, ACPI, COM2) is `machine.json`, which the state script reads:
  a state only restores into the machine it was saved from.
- `priv/reactos/programs.json` is what the app's catalogue promises (`RetroHexChat.Reactos.Catalog`,
  whose test compares the two); `scripts/reactos_shots.mjs` opens each with Win+R through v86's
  keyboard API (`keyboard_send_scancodes`/`keyboard_send_text`; Playwright's keys do not reach
  ReactOS's Start menu). A program that does not open there leaves the catalogue.
- A change to the page template (`priv/pc/index.html.eex`, `Arcade.Pc.Page`) reaches the built
  ReactOS, KolibriOS, DSL and RISC OS pages with `make pc.pages` (each written again from its
  `machine.json`, then compressed): no PC is built again.
- The PCs driven by the mouse tell a touch screen how a finger drives the pointer (`touch_hint`:
  v86 moves it as a touchpad does and clicks on a tap); a mouse sees its own hint.

## The KolibriOS family

`make build.kolibrios` writes `kolibrios/`: the project's floppy, booted every time, as v86's own
`kolibrios` profile does.
- **Licences per program, from the source.** The floppy is GPL-2 as a whole, but each program's
  folder was read: files with no shown right to redistribute (no source, "All rights reserved",
  a Borland font, ports of third-party code without terms) are taken off by `Kolibrios.Floppy`,
  each listed with its reason in `games/kolibrios.txt`; programs with their own free terms are
  named there. A new pin is read again before it ships.
- Programs open from RUN: Win+R, the path, Enter; RUN is closed with Alt+Tab then Alt+F4, each
  key sent apart (@TASKBAR polls hotkeys; one batch of scancodes is missed).
- `priv/kolibrios/programs.json` is what the app's catalogue promises
  (`RetroHexChat.Kolibrios.Catalog`, whose test compares the two). A program that does not open
  in `scripts/kolibrios_shots.mjs` leaves the catalogue.

## The RISC OS family

`make build.riscos` writes `riscos/`: RISC OS Open's ROM and HardDisc4 packed into RPCEmu-WASM,
built from source with the toolchain its README names (emsdk 3.1.25, Qt 6.5.3 wasm_multithread).
- **Not v86**: the page template's `engine: :rpcemu` gives it Qt's loader and coi-serviceworker
  (cross-origin isolation on a host without the headers); the v86 pages are unchanged by it.
- HardDisc4's licences were read app by app; what shows no right to redistribute is in
  `Riscos.Release.excluded/0` and the licence file. A new release is read again.
- Programs open from the ShellCLI (F12, `Filer_Run`), then their icon-bar icon is clicked;
  keys and clicks are held (RPCEmu polls). A program with no window of its own leaves the
  catalogue.
- RPCEmu's sources and Qt's module sources ship in `riscos/source/` (GPL).
- **A phone sees RPCEmu's whole 800x624 window** because the page is laid out at least 800 px
  wide there (the viewport's width): Qt sizes its window from the page's layout, so scaling the
  element (`transform`, `zoom`) shrinks Qt's window and adds scroll bars instead. A finger is
  the page's own: a tap clicks Select (held, RPCEmu polls), a drag drags, a finger held still
  presses Menu; the events go to the element under it inside Qt's shadow root.
- **A laptop's short window** (a 1366x768 screen leaves ~650 px) gave Qt less than RPCEmu's 624
  px and it scrolled: on a short, wide window with a mouse the page's bars go to a column at the
  left and the stage takes the whole height (CSS in the RISC OS page, `html`-qualified so it
  outweighs the template's own rules).

## The Atari ST family

`make build.atarist` writes `atarist/`: EstyJS's scripts and EmuTOS ROM, unmodified, and a floppy per
program built with mtools. Only programs whose author's own published terms let anyone share them
(quoted in `Atarist.Release.programs/0` and the licence file); MIT notices and AGPL sources ship.
A program goes in its disk's AUTO folder so it starts at boot; one that does not start under EmuTOS
in EstyJS (Megastar's MSA) or needs the monochrome monitor (Ballerburg) stays out.
- EstyJS reads the pointer as `pageX/pageY` less the canvas' `offsetLeft/offsetTop`: the page
  places its canvas `position: fixed` against the window (inside the stage, the toolbar's height
  was left out and the ST's pointer sat below the mouse).
- On a phone the games need keys: the Arcade's touch pad (`atarist` profile: arrows, FIRE as
  Space, ESC, ENTER, KEYS for the phone's keyboard) lays the screen and pad inside the page's
  `#stage` (`picture`, `area`), and a finger on the screen is the ST's left button
  (`pictureMouse`): a press of 0 ms is missed (40 ms is seen), the ST's pointer reaches the
  finger frames after the move (the press waits 200 ms), and a press over ~100 ms pushes a
  double tap past GEM's double-click time (it lasts 60 ms). `make pc.pages` writes the page
  again with the pad.
- **A program is proved by playing it, not by starting it**: its keys must move its own sprite or
  score. STOS Basic programs start under EmuTOS but get no keyboard or joystick (EmuTOS's
  `doc/incompatible.txt`): Ballpark and Square Off left (`Release.excluded/0`, and the licence
  file says why).
- EstyJS sends the arrows to the joystick (`KeypadJoystick`): a program whose menus read them as
  keys says `keys: :arrows` (Rayoïd), and the page calls `estyjs.setJoystick(false)` for its
  disk. A browser sends both Shifts as 16 (EstyJS's left Shift); the page turns the physical
  right Shift into EstyJS's 901, the ST's right Shift (Rayoïd fires with it). The pad gives a
  program its own buttons by its disk (`gameParam: "disk"`, `forGame`).
- The ST is held (`pauseResume`) until its whole floppy is downloaded and handed to EstyJS as a
  `File`, then reset: a floppy inserted while still downloading missed TOS's look at drive A on
  a slow link, and the ST came up at its desktop.

## The DSL family

`make build.dsl` writes `dsl/`: the project's CD, unmodified (the owner chose to keep its closed
Atheros module and its 30 s boot prompt), read by v86 in byte ranges.
- `.iso` is never gzipped (`arcade.compress`): ranges of a gzip copy are the wrong bytes.
- Programs open from JWM's menu; `scripts/dsl_shots.mjs` types the menu's command in an aterm
  (Ctrl+Alt+Enter) and waits for the desktop's icons, not the clock. A program that needs the
  network or a file first (xTris, Slide Puzzle, xzgv) leaves the catalogue.

## The PDP-11 family

`make build.pdp11` writes `pdp11/`: the emulator's scripts and two disks from its author's repository
at one commit, unmodified. Only Unix V5 and 2.11BSD ship (Caldera's 2002 licence, the BSD licence);
DEC's systems never do. Two of the emulator's files carry no notice: the owner chose to ship them,
credited (`engines/pdp11_js.txt`).
- Text goes into the console through its own paste handler; prompts are matched trimmed.
- `scripts/pdp11_shots.mjs` proves each program's quit (a typed `echo DONE<n>` must come back);
  a program that does not return to `#` leaves the catalogue (hack, monop, canfield, warp, the
  2.11BSD chess), and so does one that does not work on the disk: Battlestar's rooms print blank
  or garbage (its `battle_strings`, of 2000, does not match the binary). On Unix V5 the interrupt
  is DEL, which the console's Backspace key sends (the Delete key and Ctrl+C do nothing there;
  `#` rubs out a letter, `@` the line); ^D logs out.
- A phone's keyboard names no key for its letters (Android), so the terminal's keydown sends
  nothing and the keyboard writes its words into the console's append-only textarea. On a touch
  screen the page reads it from a field of its own (`#phone_keys`, as v86 keeps its phone
  keyboard): what the field gains is typed, what it loses is DEL, Enter is CR; the console is
  read-only and hands its focus to the field.
- 80 columns on a phone held upright are ~7 px letters: on a touch screen the console keeps 11 px
  and long lines wrap (shell and text games read well); sideways, the 80 columns return, and the
  page's touch hint says so for the full-screen games.
- Screens are cleared for pictures by writing newlines to the display (`vt52Write(0, 10)`) and
  emptying the textarea; VT52 erase codes do not clear its scrollback.

## Phone touch pad

`priv/touch_pad/touchpad.{js,css}` (ours, versioned) give every game an on-screen pad and a
full-screen picture on touch devices; on a desktop they only fit the picture of the engines whose
canvas keeps a fixed size (DOOM, Wolfenstein, Quake II) to the window. `mix arcade.touch_pad`
(`make touchpad`) copies them beside each game and injects them into its `index.html` between
`<!-- rhc-touch:begin/end -->` markers — idempotent, run by `mix arcade.build` at the end, and
re-runnable over a built tree. Key profiles per engine family live in `touchpad.js`; the
game → profile map in `lib/mix/tasks/arcade/touch_pad.ex`.

## Licences

Every game's page links a licence file, `priv/static/arcade/licenses/<game>.txt`, which
`mix arcade.licenses` (`make licenses`) assembles from hand-written texts in `priv/licenses/`:
`games/<game>.txt` (the data's terms, quoted verbatim from primary sources), `engines/<part>.txt`
(each engine's licence and the **exact commit** built) and `texts/` (full licence texts copied
beside them). Engines are cloned at pinned commits (`BuildDoomEngine.refs/0`), and a test
fails if an engine text names another. A game without its text is skipped: titles get theirs
as their videos are made.

## Gzip copies

`mix arcade.compress` (`make compress`, last step of `mix arcade.build`, and run again by
`arcade.touch_pad` and `arcade.licenses`) writes `<file>.gz` beside every file that shrinks;
the static nginx serves them with `gzip_static on`. It serves a `.gz` **even when it is older
than its file**, so any step that changes the tree must end with `mix arcade.compress` before
the upload. The static host is Sun (Ashburn, since 2026-12-11; before, Moon in Helsinki
delivered ~200 KB/s to the Americas): ~130 ms from Brazil, Freedoom's 10 MB in ~4 s. A
game's size is still its wait.

## Where the output goes

`../retro_hex_chat_infra` → `make deploy-static-arcade` uploads `priv/static/arcade/` to
`static.retrohexchat.app/arcade`, which the app's `/play/arcade/<game>` redirects to. Run
`make dry-run-static-arcade` there first.
