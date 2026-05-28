# Contributing

Thanks for the interest. This project is a thin build orchestrator over
upstream game engines, so most contributions fall into one of three shapes.

## Adding a new game

The mechanical path:

1. Add a downloader module under `lib/mix/tasks/arcade/game_data/`. Copy the
   closest existing module (gzip-wrapped WAD, GitHub release zip, 7z
   self-extracting exe, npm tarball, …) and adapt the URL and extraction
   logic.
2. Register the game in `lib/mix/tasks/arcade/build.ex` under the matching
   engine list (`@doom_games`, `@quake_games`, `@scummvm_games`, …).
3. Run `mix arcade.build --only <family>` to validate end-to-end.
4. Document the new title in `README.md` (the catalog table for that family)
   and in `docs/arcade-build.md`.

**Legal requirement:** only add games that are FOSS, public demos, or
commercial games explicitly released as freeware by their rights holders.
Include the source URL and a short note about the legal status in your PR.

## Upgrading an upstream engine

Most engine builds pin via `--depth=1 git clone`, so you get whatever is on
`main`/`master` at build time. To pin a specific revision:

1. Edit the relevant `Build*Engine` module — replace the bare clone with
   `git clone` + `git checkout <sha>` (or use `--branch <tag>`).
2. Re-run the full `mix arcade.build --only <family>` to confirm the build
   still works.
3. Mention the upstream commit / tag in the PR description and in
   `CHANGELOG.md`.

## Fixing a build bug

If a build fails on a particular machine but passes elsewhere, the most
likely causes are:

- Emscripten or CMake version skew → check `emcc --version`, `cmake --version`.
- Missing host tool → check `make help` for prereqs.
- Upstream-side change (a repo moved, a tag was deleted) → may need to pin a
  revision.

Please include the relevant section of `logs/<family>.log` in any bug
report.

## Code style

- `mix format` is the law (`make format.check` in CI).
- Public functions get `@spec`.
- Side effects (downloads, shell calls) live in the build modules; pure
  helpers (parsing, packaging logic) are easier to read in isolation.
- No comments narrating what the code does — the code already does that.
  Comments are reserved for the *why* of a non-obvious decision (the `-j1`
  comment in `BuildQuake2Engine` is the model).

## Running checks locally

```bash
make format.check    # mix format --check-formatted
make compile         # mix compile --warnings-as-errors
make test            # mix test
```

CI runs the same three commands on every push and pull request.
