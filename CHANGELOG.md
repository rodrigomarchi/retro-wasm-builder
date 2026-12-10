# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **DOS Prompt** (`freedos`, `make build.dos`): FreeDOS 1.4 on the v86 emulator, booting a
  hard disk written entirely by script — 154 FreeDOS packages laid by FreeDOS's own installer
  table, FreeDOS's boot code assembled with nasm, SeaBIOS built from source, the disk split into
  zstd parts fetched on demand. Every package's source and licence published beside it.
- `make test.dos.boot` (boots the PC in Node and runs DOS test scripts), `make measure.dos`.

### Changed

- Toolchain: Erlang 28.5.0.8 / Elixir 1.20.4.
- `mix arcade.compress` leaves `.zst` files alone.

## [0.1.0] — 2026-05-28

Initial public release. Thirteen games across six engine families, all built
reproducibly from upstream source.

### Added

- **DOOM family** (Dwasm engine, shared across 7 titles):
  `doom_shareware`, `freedoom1`, `freedoom2`, `freedm`, `chex_quest`,
  `hacx`, `rekkr`
- **Quake family** (Qwasm engine, 2 titles): `quake_shareware`, `librequake`
- **Quake II** (Qwasm2 engine, with embedded data): `quake2_shareware`
- **Wolfenstein 3D** (ECWolf-JS engine): `wolfenstein_3d`
- **Half-Life** (Xash3D-FWGS, pre-built WASM from npm): `halflife_uplink`
- **ScummVM adventures** (shared engine + per-game plugins, HTTP filesystem):
  `scummvm_bass`, `scummvm_drascula`, `scummvm_dreamweb`, `scummvm_fotaq`,
  `scummvm_lure`, `scummvm_soltys`
- Mix tasks under `mix arcade.*` with `--only <family>` and `--skip-engines`
  flags
- `Makefile` with 19 convenience targets (`make help`)
- `scripts/serve.py` — local static server with COOP/COEP headers for
  cross-origin isolation (DOOM/Quake `SharedArrayBuffer` requirement)
- GitHub Actions CI: format + compile (warnings as errors) + test

### Notes

- Built game assets are intentionally not committed; `priv/static/arcade/` is
  gitignored. Reproduce the binaries by cloning and running `make build`.
- `BuildQuake2Engine` forces `-j1` to work around a race condition in the
  upstream Qwasm2 Makefile (side modules vs. final link).
