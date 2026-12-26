# Repository map

Fledge is a Bevy-inspired Entity Component System (ECS) framework for Dart and Flutter, built for 2D games. Its packages split game data (components) from logic (systems), run those systems in ordered schedules, and render through a separate render world.

This map is for people and agents who need to find their way around quickly. It names files and symbols as they exist today; if one has moved, trust the code.

## Top-level folders and files

| Path | What it holds |
| --- | --- |
| `packages/` | The published `fledge_*` packages (core, render and plugin tiers). See [framework.md](framework.md). |
| `examples/` | `basic_ecs` and `advanced_ecs` (pure-Dart console apps) and `drifter` (a Flutter desktop game, also embedded in the docs site). |
| `integration/` | `all_plugins`: a test-only workspace member that adds every plugin and asserts `checkScheduleOrdering()` is empty. |
| `docs/` | The docs and marketing site, a Flutter web app (`fledge_docs`). Markdown pages live in `docs/assets/docs/`. Also this map (`docs/map/`) and the design guide (`docs/design/`). See [docs-app.md](docs-app.md). |
| `scripts/` | `release.dart` (cuts a lockstep release) and `publish-all.sh` (manual pub.dev publish). |
| `.github/` | CI and publish workflows, an issue template folder and the PR template. |
| `.claude/` | Tracked agent definitions (`.claude/agents/*.md`: an architect plus one per package), one hook (`hooks/format_dart.dart`) and the shared `settings.json`. |
| `pubspec.yaml` | The workspace root: lists every member, the Melos scripts and the one `meta` override. |
| `CLAUDE.md` | Working notes for coding agents: architecture, commands, conventions. |
| `CONTRIBUTING.md` | Contributor guide, including package dependency order. |
| `README.md` | Public overview and feature list. |
| `CHANGELOG.md` | Workspace changelog, written by the release script. |
| `cliff.toml` | git-cliff changelog configuration. No script or workflow in the repo calls it; changelogs come from `melos version`. |
| `LICENSE` | Apache 2.0. |
| `.gitattributes` | `* text=auto eol=lf`. |

Untracked but present after setup: `.dart_tool/`, `pubspec.lock`, `build/`. `projects/` (games built on Fledge) is gitignored and is never referenced by the framework.

## Run, test and build

```bash
dart pub global activate melos     # once
melos bootstrap                    # install workspace deps
melos run build_runner             # generate .g.dart (needed before analyze/test)
melos run analyze
melos run test                     # test:dart, then test:flutter
melos run format                   # CI fails on unformatted code
melos run docs:check               # analyze every ```dart block in the docs

cd docs && flutter run -d chrome   # run the docs site
cd examples/drifter && flutter run -d linux   # or macos / windows
```

One test file: `cd packages/fledge_ecs && dart test test/query_test.dart` (use `flutter test` in Flutter packages). Do not run `melos run clean`: it wipes the global pub cache.

## Area maps

| File | Covers |
| --- | --- |
| [framework.md](framework.md) | Package tiers, `App`, schedules and the scheduler, the two-world render split, code generation. |
| [docs-app.md](docs-app.md) | The docs Flutter app: routes, pages, widgets, state, content and its checks. |
| [build-and-release.md](build-and-release.md) | Melos scripts, CI jobs, docs deploy, releases and publishing. |
| [../design/README.md](../design/README.md) | The docs app's look: colours, type, spacing, components, layouts, golden pictures. |
