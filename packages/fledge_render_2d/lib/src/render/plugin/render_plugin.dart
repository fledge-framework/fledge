import 'package:fledge_assets/fledge_assets.dart' show Assets;
import 'package:fledge_ecs/fledge_ecs.dart';

import '../../backend/canvas_render_context.dart' show CanvasSpriteDrawer;
import '../../backend/gpu_render_context.dart' show GpuSpriteDrawer;
import '../../sprite/sprite_render_node.dart' show SpriteDrawer;
import '../../sprite/texture.dart' show Texture;
import '../../transitions/transition_state.dart' show TransitionCompleted;
import '../../widget/fledge_render_view.dart' show FledgeRenderView;
import '../../widget/view_pass.dart' show ViewPasses;
import '../context/render_context.dart';
import '../extract/extract.dart';
import '../world/render_world.dart';

/// Who is drawing the render world, and whether extraction waits for them.
///
/// Every [FledgeRenderView] on screen counts itself in while it is mounted
/// ([attach]/[detach]). With [onlyWhenViewed] (set by
/// `RenderPlugin(extractOnlyWhenViewed: true)`), [RenderExtractionSystem]
/// skips frames while [count] is zero, so a headless app (tests, tools, a
/// dedicated server) pays nothing for extraction. The render world then
/// keeps the last frame it was built for.
class RenderViewers {
  /// Creates the resource; see [onlyWhenViewed].
  RenderViewers({this.onlyWhenViewed = false});

  /// Whether extraction runs only while a view is attached.
  final bool onlyWhenViewed;

  int _count = 0;

  /// How many views are drawing the render world.
  int get count => _count;

  /// Whether extraction should run this frame.
  bool get wanted => !onlyWhenViewed || _count > 0;

  /// A view starts drawing the render world.
  void attach() => _count++;

  /// A view stops drawing the render world.
  void detach() {
    if (_count > 0) _count--;
  }
}

/// System that extracts render data from the main world to the render world.
///
/// Runs in [Schedules.extract], immediately after the per-frame
/// `first → preUpdate → update → postUpdate → last` chain and before
/// any [Schedules.render] systems. Clears the render world and runs
/// all registered extractors. Render systems then run in
/// [Schedules.render] against the freshly built render world. Skips the
/// frame when [RenderViewers.wanted] is false (no view attached and the
/// plugin set to extract only when viewed).
class RenderExtractionSystem implements System {
  /// Name used in [SystemMeta] and for `before:`/`after:`.
  static const String systemName = 'renderExtraction';

  @override
  SystemMeta get meta => const SystemMeta(
    name: systemName,
    resourceReads: {Extractors},
    resourceWrites: {RenderWorld},
  );

  @override
  RunCondition? get runCondition => null;

  @override
  bool shouldRun(World world) => true;

  @override
  void run(World world) {
    final extractors = world.getResource<Extractors>();
    final renderWorld = world.getResource<RenderWorld>();

    if (extractors == null || renderWorld == null) return;
    if (world.getResource<RenderViewers>()?.wanted == false) return;

    // Clear previous frame's render data
    renderWorld.clear();

    // Run all extractors to populate render world
    for (final extractor in extractors.all) {
      extractor.extract(world, renderWorld);
    }
  }
}

/// Plugin that sets up render extraction and backend drawer wiring
/// for ECS-based games.
///
/// Registers:
/// - [Extractors] resource for registering component extractors
/// - [RenderWorld] resource for storing extracted render data
/// - [RenderBackendResource] with the selected [backend]
/// - [SpriteDrawer] resource matched to [backend]
///   ([CanvasSpriteDrawer] or [GpuSpriteDrawer])
/// - [RenderExtractionSystem] in [Schedules.extract]
///
/// ## Usage
///
/// ```dart
/// app.addPlugin(RenderPlugin(backend: RenderBackend.canvas));
///
/// // Register extractors in your game plugin
/// final extractors = app.world.getResource<Extractors>()!;
/// extractors.register(SpriteExtractor());
/// extractors.register(ParticleExtractor());
/// ```
///
/// The extraction system runs automatically each frame in
/// [Schedules.extract] — after all game logic (`update`/`postUpdate`/
/// `last`) has completed and before any [Schedules.render] systems —
/// populating the [RenderWorld] with data for rendering.
class RenderPlugin implements Plugin {
  App? _app;

  /// Which rendering backend to install.
  ///
  /// Defaults to [RenderBackend.canvas]. This selection determines
  /// both the [RenderBackendResource] value and which concrete
  /// [SpriteDrawer] is inserted — [CanvasSpriteDrawer] for
  /// [RenderBackend.canvas] and [GpuSpriteDrawer] for
  /// [RenderBackend.gpu].
  final RenderBackend backend;

  /// Whether extraction runs only while a [FledgeRenderView] is attached
  /// ([RenderViewers]). Off by default: the render world is rebuilt every
  /// frame, as code that reads it without a view expects. Turn it on in an
  /// app that also runs headless (tests, tools, servers) to skip the work
  /// when nothing draws.
  final bool extractOnlyWhenViewed;

  /// Creates a render plugin.
  RenderPlugin({
    this.backend = RenderBackend.canvas,
    this.extractOnlyWhenViewed = false,
  });

  @override
  void build(App app) {
    _app = app;

    // Insert core render resources
    app.insertResource(Extractors());
    app.insertResource(ViewPasses());
    app.insertResource(RenderWorld());
    app.insertResource(RenderViewers(onlyWhenViewed: extractOnlyWhenViewed));
    app.insertResource(RenderBackendResource(backend));

    // Assets store for textures — the Canvas backend resolves each
    // `TextureHandle` (and, going forward, `Handle<Texture>`) against
    // this store to fetch the underlying `dart:ui.Image`.
    final textures = Assets<Texture>();
    app.insertResource<Assets<Texture>>(textures);

    // Install the matching sprite drawer for the selected backend.
    // Previously lived in a separate `SpriteBackendPlugin` to avoid a
    // package cycle; now that render infra and 2D live in the same
    // package, this can happen inline.
    switch (backend) {
      case RenderBackend.canvas:
        final drawer = CanvasSpriteDrawer()..attachAssets(textures);
        app.insertResource<SpriteDrawer>(drawer);
      case RenderBackend.gpu:
        app.insertResource<SpriteDrawer>(GpuSpriteDrawer());
    }

    // Transition-completion signal, emitted by TransitionFadeSystem
    // when a fade transition finishes. Register it here so apps that
    // use transitions don't have to remember to addEvent themselves.
    app.addEvent<TransitionCompleted>();

    // Extraction runs in its own schedule so render logic isn't
    // interleaved with per-frame `last` cleanup systems.
    app.addSystem(RenderExtractionSystem(), schedule: Schedules.extract);
  }

  @override
  void cleanup() {
    _app?.world.removeResource<Extractors>();
    _app?.world.removeResource<RenderWorld>();
    _app?.world.removeResource<RenderViewers>();
    _app?.world.removeResource<RenderBackendResource>();
    _app?.world.removeResource<SpriteDrawer>();
    _app?.world.removeResource<Assets<Texture>>();
    _app = null;
  }
}
