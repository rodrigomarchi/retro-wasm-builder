.PHONY: help setup deps compile clean clean.all pc.pages \
        build build.doom build.quake build.quake2 build.wolf3d build.halflife build.scummvm \
        build.dos build.reactos build.kolibrios build.riscos build.atarist build.dsl build.pdp11 test.dos.boot test.dos.programs measure.dos \
        build.skip-engines touchpad licenses compress \
        serve \
        format format.check test lint

# ---------------------------------------------------------------------
# retro-wasm-builder — Development Makefile
# ---------------------------------------------------------------------

help: ## Show this help
	@grep -E '^[a-zA-Z0-9_\.-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-22s\033[0m %s\n", $$1, $$2}'

# ---------------------------------------------------------------------
# Setup / Elixir
# ---------------------------------------------------------------------

setup: deps compile ## Install deps and compile

deps: ## Fetch Hex dependencies
	mix deps.get

compile: ## Compile the project
	mix compile

# ---------------------------------------------------------------------
# Arcade builds
# ---------------------------------------------------------------------

build: ## Build all arcade games (~10-15 min, needs emcc)
	mix arcade.build

build.doom: ## Build only DOOM-engine games (7 titles)
	mix arcade.build --only doom

build.quake: ## Build only Quake I games (Qwasm + FTEQW)
	mix arcade.build --only quake

build.quake2: ## Build only Quake II games
	mix arcade.build --only quake2

build.wolf3d: ## Build only Wolfenstein 3D
	mix arcade.build --only wolf3d

build.halflife: ## Build only Half-Life: Uplink (npm engine + compiled hlsdk)
	mix arcade.build --only halflife

build.scummvm: ## Build only ScummVM adventures (6 titles)
	mix arcade.build --only scummvm

build.dos: ## Build only the DOS Prompt: FreeDOS 1.4 on v86 (needs nasm, mtools, docker)
	mix arcade.build --only dos

build.reactos: ## Build only the ReactOS PC: ReactOS 0.4.16 on v86, opening at its desktop (needs xorriso, mtools, node, docker)
	mix arcade.build --only reactos

build.kolibrios: ## Build only the KolibriOS PC: KolibriOS on v86, booting its official floppy (needs p7zip, docker)
	mix arcade.build --only kolibrios

build.riscos: ## Build only the RISC OS PC: RISC OS 5 on RPCEmu-WASM (installs emsdk 3.1.25 and Qt 6.5.3 for WebAssembly in tmp/riscos)
	mix arcade.build --only riscos

build.atarist: ## Build only the Atari ST PC: EmuTOS on EstyJS, a floppy per program (needs mtools)
	mix arcade.build --only atarist

build.dsl: ## Build only the DSL PC: Damn Small Linux 4.11 RC2's CD, as published, on v86
	mix arcade.build --only dsl

build.pdp11: ## Build only the PDP-11 PC: Unix V5 and 2.11BSD on Paul Nankervis's emulator (needs zstd)
	mix arcade.build --only pdp11

DOS_GAME := priv/static/arcade/freedos
DOS_CHECK := node scripts/dos_boot_check.mjs --game $(DOS_GAME)

test.dos.programs: ## Every program in priv/dos/programs.json starts and quits back to C:\> on the real PC (needs make serve)
	node scripts/dos_programs_check.mjs

test.dos.boot: ## Boot the built DOS PC in Node: a clean boot, then every test/dos/runtests script
	$(DOS_CHECK) --screen-has "RetroHexChat DOS" --screen-lacks "Invalid drive" --screen-lacks "Bad command"
	@for script in test/dos/runtests/*.bat; do \
	  expected="$${script%.bat}.expected"; \
	  echo "── $$script"; \
	  mix arcade.dos.test_disk "$$script" tmp/dos/test.img && \
	  $(DOS_CHECK) --test-disk tmp/dos/test.img --expect "$$expected" > tmp/dos/check.log 2>&1 || \
	  { cat tmp/dos/check.log; exit 1; }; \
	  tail -1 tmp/dos/check.log; \
	done

measure.dos: ## Time the DOS PC in Chromium over a slow, far network (SCENARIO=session|idle|jank; needs make serve)
	node scripts/dos_measure.mjs $(or $(SCENARIO),session)

build.skip-engines: ## Re-package games reusing existing engine binaries
	mix arcade.build --skip-engines

touchpad: ## Re-apply the phone touch pad to the built games (no engine rebuild)
	mix arcade.touch_pad

pc.pages: ## Write the ReactOS, KolibriOS, DSL, RISC OS and Atari ST PCs' pages again from their machine.json (no rebuild)
	mix arcade.pc_pages

licenses: ## Write each game's licence and credits file into the built tree (no rebuild)
	mix arcade.licenses

compress: ## Write the gzip copies the static server sends (run after any change to the tree)
	mix arcade.compress

# ---------------------------------------------------------------------
# Serve
# ---------------------------------------------------------------------

serve: ## Serve priv/static/arcade locally with COOP/COEP headers (port 4001)
	python3 scripts/serve.py

# ---------------------------------------------------------------------
# Quality
# ---------------------------------------------------------------------

format: ## Run mix format
	mix format

format.check: ## Verify formatting without writing
	mix format --check-formatted

test: ## Run the test suite
	mix test

lint: format.check ## All static analysis (currently just format check)

# ---------------------------------------------------------------------
# Clean
# ---------------------------------------------------------------------

clean: ## Remove built arcade assets
	rm -rf priv/static/arcade/*
	rm -rf logs

clean.all: clean ## Remove arcade assets + _build + deps
	rm -rf _build deps
