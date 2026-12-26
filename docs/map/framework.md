# Framework map

The `fledge_*` packages under `packages/`, all versioned together (0.8.2 at the time of writing). `CONTRIBUTING.md` has the exact dependency order.

## Package tiers

| Tier | Packages |
| --- | --- |
| Core (pure Dart) | `fledge_ecs`, `fledge_ecs_annotations`, `fledge_ecs_generator`, `fledge_assets` |
| Render (Flutter) | `fledge_render_2d`, `fledge_camera_2d`, `fledge_lighting_2d`, `fledge_ui`, `fledge_debug` |
| Plugins | `fledge_audio`, `fledge_input`, `fledge_window`, `fledge_tiled`, `fledge_physics`, `fledge_yarn`, `fledge_save`, `fledge_calendar`, `fledge_tween`, `fledge_particles`, `fledge_net`, `fledge_net_steam` |

`fledge_calendar`, `fledge_net` and `fledge_net_steam` are pure Dart; the other plugins depend on Flutter. There is no `fledge_render` or `fledge_time` package any more (merged into `fledge_render_2d` and renamed `fledge_calendar`).

## `fledge_ecs`: app, world, scheduling

| File | Symbols that matter |
| --- | --- |
| `lib/src/app.dart` | `App`: fields `world` and `scheduler`; `addPlugin`, `insertResource`, `addEvent`, `addSystem(system, schedule:)`, `configureSet`, `run()`, `tick()`, `checkScheduleOrdering()`. The constructor inserts a default `FixedTimestep()`. |
| `lib/src/world.dart` | `World` (entities, components, resources, events), `EntityCommands`. |
| `lib/src/plugin.dart` | `Plugin` (`build(App)`), `PluginGroup`, `FunctionPlugin`. |
| `lib/src/system/schedule_label.dart` | `Schedule` (value type) and `Schedules`: `startup`, `first`, `preUpdate`, `fixedFirst`…`fixedLast`, `update`, `postUpdate`, `last`, `extract`, `render`. |
| `lib/src/system/schedule.dart` | `Scheduler` (`addSystemToSchedule`, `runSchedule`, `runFixedIfDue`), `SystemStage`, `OrderingAmbiguity`. |
| `lib/src/system/system.dart` | `SystemMeta` (`name`, `reads`, `writes`, `resourceReads`, `resourceWrites`, `before`, `after`, `sets`), `System`, `SyncSystem`, `FunctionSystem`, `AsyncFunctionSystem`. |
| `lib/src/system/standard_sets.dart` | `FirstSets` (`frameStart` → `platform` → `input` → `content`) and `UpdateSets` (`receive` → `simulate`), used to order systems across packages that can't import each other. |
| `lib/src/fixed_timestep.dart` | `FixedTimestep` (default 60 Hz, 5 catch-up steps). |
| `lib/src/query/` | Queries and filters. |
| `lib/src/plugins/` | `time_plugin.dart`, `frame_limiter_plugin.dart`. |
| Also | `archetype/`, `change_detection/`, `hierarchy/`, `observer/`, `state/`, `reflection/`, `event.dart`, `resource.dart`. |

`App.tick()` order: `world.updateEvents()`, then `startup` (first tick only), `first`, `preUpdate`, the fixed chain via `runFixedIfDue` (0..N times), `update`, `postUpdate`, `last`, `extract`, `render`, then `world.advanceTick()`.

Systems in a schedule run one at a time in an order computed once from `before:`/`after:`, sets and, for conflicting pairs with no explicit order, registration order. `checkScheduleOrdering()` lists the pairs that fell back to registration order; `integration/all_plugins/test/all_plugins_ordering_test.dart` asserts that list is empty with every plugin added.

## `fledge_render_2d`: the two-world split

| File | Symbols that matter |
| --- | --- |
| `lib/src/render/world/render_world.dart` | `RenderWorld`: wraps its own `World`; `clear()` drops entities each frame but keeps resources; `addSprite`, `insertResource`, `insert`, `despawn`, `query1`… |
| `lib/src/render/extract/extract.dart` | `Extractor` (`extract(World mainWorld, RenderWorld renderWorld)`), `ComponentExtractor`, `Extractors` (registry resource), `ExtractSystem`, `ExtractComponent`. |
| `lib/src/render/plugin/render_plugin.dart` | `RenderExtractionSystem` (`systemName = 'renderExtraction'`; reads `Extractors`, writes `RenderWorld`), `RenderPlugin` (`backend`, `extractOnlyWhenViewed`). |
| `lib/src/widget/fledge_render_view.dart` | `FledgeRenderView`, the Flutter widget that paints the render world. |
| Also | `render/graph/`, `render/layer/`, `render/stages/`, `render/context/`, plus `sprite/`, `atlas/`, `animation/`, `transform/`, `material/`, `batch/`, `backend/`, `character/`, `transitions/`. |

The main world holds game state. The render world is rebuilt from extractors every frame, so nothing in it may be treated as persistent except its resources.

## Code generation

- `fledge_ecs_annotations/lib/fledge_ecs_annotations.dart`: `@component`, `@system` and related annotations.
- `fledge_ecs_generator`: `lib/builder.dart` (`fledgeEcsBuilder`), `lib/src/component_generator.dart`, `lib/src/system_generator.dart`; `build.yaml` writes `.g.dart` next to the source (`build_to: source`, `auto_apply: dependents`).
- `Query1..4<T>` parameters become `reads:`, `QueryMut1..4<T>` become `writes:`. Generated files are gitignored; run `melos run build_runner` before analyze and test.
- `@reflectable` is reserved but not implemented.

## Not found

- No GPU-specific package: the GPU path is `GpuSpriteDrawer` inside `fledge_render_2d`, picked by `RenderPlugin(backend:)`.
- No 3D packages.
