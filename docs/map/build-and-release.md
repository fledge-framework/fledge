# Build and release map

## Workspace and Melos

The root `pubspec.yaml` is a pub workspace (`workspace:` lists all 21 packages, the three examples, `integration/all_plugins` and `docs`), so every member shares one resolution and one root `.dart_tool/`. The only override is `meta: ^1.18.3`; the comment above it explains why `test_api` must not be overridden.

Melos scripts (in the root `pubspec.yaml`):

| Script | Runs |
| --- | --- |
| `analyze` | `melos exec -- dart analyze .` |
| `test` | `test:dart` then `test:flutter` |
| `test:dart` / `test:flutter` | `melos exec -c 1 -- dart test` / `flutter test`, split by whether a package depends on Flutter |
| `format` | `melos exec -- dart format .` |
| `build_runner` | `melos exec -c 1 -- dart run build_runner build` in packages that depend on it |
| `docs:check` | `cd docs && dart run tool/check_snippets.dart` |
| `publish:dry` | `dart pub publish --dry-run` in each package |
| `release` | `dart run scripts/release.dart` (reads `VERSION`) |
| `clean` | `dart pub cache clean`. Avoid: it wipes the global pub cache. |

## CI: `.github/workflows/ci.yml`

Runs on pushes and PRs to `main`, and by hand.

| Job | OS | Does |
| --- | --- | --- |
| `format` | Linux | `dart format --set-exit-if-changed .` in every package |
| `analyze` | Linux, Windows, macOS | `melos run build_runner`, `melos run analyze` |
| `test` | Linux, Windows, macOS | `melos run build_runner`, `melos run test` |
| `pana` | Linux | Package scoring; only on `v*` tags or manual runs |
| `build-examples` | Linux, Windows, macOS | `basic_ecs` (build_runner, then `dart compile exe`), `advanced_ecs` (`dart compile exe`), `drifter` (`flutter build linux|windows|macos --release`) |
| `build-docs` | Linux | `check_snippets.dart`, then `flutter build web` in `docs/` |
| `tag-release` | Linux | On a push to `main` whose subject starts `chore(release): v`, after all checks pass: refuses an existing tag, pushes `vX.Y.Z`, dispatches `publish-packages.yml` on that tag |
| `deploy-docs` | Linux | On a push to `main`, after checks: if anything under `docs/` changed, `melos bootstrap`, `flutter build web --release`, deploy to Firebase Hosting (live channel) |

## Releases

- `scripts/release.dart X.Y.Z [--dry-run]`: bumps every `packages/fledge_*` to the same version via one `melos version` call, rewrites `fledge_*: ^X.Y.Z` pins in the docs and READMEs and `kFledgeVersion` in `docs/lib/app/version.dart`, writes per-package and root `CHANGELOG.md` entries, and creates the `chore(release): vX.Y.Z` commit. It does not push.
- Pushing that commit to `main` sets off `tag-release` in CI, which triggers `publish-packages.yml`.
- `.github/workflows/publish-packages.yml`: runs on `v*.*.*` tags (or by hand against a tag ref; pub.dev OIDC only accepts tag refs). It resolves the version, bootstraps, lifts release notes from `CHANGELOG.md` into a GitHub Release and publishes the packages in its `PACKAGES` list.
- `scripts/publish-all.sh`: manual, idempotent publish in dependency order (skips versions pub.dev already has, retries on failure). Needed for a new package's first publish, which OIDC can't do.
- Never hand-write a commit subject starting `chore(release): v`.

## Not found

- No CI job runs `docs/design/goldens/theme_test.dart`; it is run by hand.
- No mobile or web build of the examples in CI (desktop only; the docs web build covers drifter as a library).
- `cliff.toml` is not called by any script or workflow.
