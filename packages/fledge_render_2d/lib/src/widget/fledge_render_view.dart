import 'dart:ui' show BlendMode, Canvas, Color, Offset, Paint, Rect;

import 'package:fledge_ecs/fledge_ecs.dart' show App;
import 'package:flutter/widgets.dart'
    show
        BuildContext,
        CustomPaint,
        CustomPainter,
        Listenable,
        SizedBox,
        Size,
        State,
        StatefulWidget,
        View,
        Widget;

import '../backend/canvas_render_context.dart' show CanvasSpriteDrawer;
import '../render/camera_view.dart'
    show activeCameraVisibleWorldRect, paintActiveCameraView;
import '../render/plugin/render_plugin.dart' show RenderViewers;
import '../render/world/render_world.dart' show RenderWorld;
import '../sprite/extracted_sprite.dart' show ExtractedSprite;
import '../sprite/sprite.dart' show TextureHandle;
import '../sprite/sprite_render_node.dart' show BackendSpriteData, SpriteDrawer;
import 'view_pass.dart' show ViewPasses;

/// A widget that paints an [App]'s render world through the installed
/// [SpriteDrawer].
///
/// This is the widget-side plumbing for the sprite pipeline: it owns
/// the frame-lifecycle handshake (`beginFrame` / `endFrame`) with
/// [CanvasSpriteDrawer], reads [ExtractedSprite]s from the app's
/// [RenderWorld], sorts them by [ExtractedSprite.sortKey], groups
/// contiguous same-texture runs into batches, and submits each batch
/// to [SpriteDrawer.drawSpriteBatch].
///
/// Callers still drive the game loop themselves (e.g. via an
/// `AnimationController` ticker calling `App.tick`). `FledgeRenderView`
/// only paints; it does not tick.
///
/// ## Repaint policy
///
/// The view repaints every time the enclosing widget rebuilds, and also
/// whenever [repaint] notifies: give it a listenable the game loop ticks
/// once a frame (e.g. a `ValueNotifier<int>` bumped after `App.tick`) and
/// the world is repainted every frame without rebuilding any widget.
///
/// While mounted, the view counts itself in [RenderViewers], so an app built
/// with `RenderPlugin(extractOnlyWhenViewed: true)` extracts only while some
/// view is drawing.
class FledgeRenderView extends StatefulWidget {
  /// The Fledge app whose render world will be painted.
  final App app;

  /// Optional solid fill drawn before sprites. `null` = transparent.
  final Color? backgroundColor;

  /// Repaints the view whenever it notifies (once a frame, from the game
  /// loop), without a rebuild. `null` = repaint only on rebuild.
  final Listenable? repaint;

  /// Creates a render view.
  const FledgeRenderView({
    super.key,
    required this.app,
    this.backgroundColor,
    this.repaint,
  });

  @override
  State<FledgeRenderView> createState() => _FledgeRenderViewState();
}

class _FledgeRenderViewState extends State<FledgeRenderView> {
  RenderViewers? _viewers;

  void _attach() {
    _viewers = widget.app.world.getResource<RenderViewers>()?..attach();
  }

  void _detach() {
    _viewers?.detach();
    _viewers = null;
  }

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(FledgeRenderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.app != widget.app) {
      _detach();
      _attach();
    }
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    // `SizedBox.expand` forces the CustomPaint to occupy its
    // parent's constraints. Without it, a childless `CustomPaint`
    // collapses to `Size.zero` and the painter is called with an
    // empty rect — silent zero-pixel rendering.
    return SizedBox.expand(
      child: CustomPaint(
        painter: _FledgeRenderPainter(
          app: app,
          backgroundColor: widget.backgroundColor,
          devicePixelRatio: View.maybeOf(context)?.devicePixelRatio ?? 1,
          repaint: widget.repaint,
        ),
      ),
    );
  }
}

class _FledgeRenderPainter extends CustomPainter {
  final App app;
  final Color? backgroundColor;
  final double devicePixelRatio;

  _FledgeRenderPainter({
    required this.app,
    required this.backgroundColor,
    required this.devicePixelRatio,
    super.repaint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (backgroundColor != null) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Paint()..color = backgroundColor!,
      );
    }

    final drawer = app.world.getResource<SpriteDrawer>();
    final renderWorld = app.world.getResource<RenderWorld>();
    if (drawer == null || renderWorld == null) return;

    // Canvas backend needs a live `Canvas` handle per frame. Other
    // backends (e.g. the GPU stub) ignore this handshake.
    final canvasDrawer = drawer is CanvasSpriteDrawer ? drawer : null;
    // Camera-aware sprite pass: if the app has an ActiveCameraView
    // resource, translate the canvas so the camera's world position
    // sits at the widget centre. Games without a camera (or before
    // the camera plugin has run its first tick) fall through to a
    // no-op — sprites draw at their raw world coordinates. A sub-pixel
    // scrolling camera hands over an offscreen canvas instead.
    final passes = app.world.getResource<ViewPasses>()?.passes ?? const [];
    paintActiveCameraView(app.world, canvas, size, (target) {
      final visible = activeCameraVisibleWorldRect(app.world, size);
      canvasDrawer?.beginFrame(target);
      try {
        // The order is ViewPass's: behind, sprites, over, emissive.
        for (final pass in passes) {
          pass.paintBehind(app.world, target, visible);
        }
        // Sorted once; the emissive ones (drawn after the passes) are a
        // stable split of the same order.
        final sorted = sortedSprites(renderWorld);
        drawSortedSprites(
          sorted,
          drawer,
          where: passes.isEmpty ? null : (s) => !s.emissive,
        );
        if (passes.isNotEmpty) {
          for (final pass in passes) {
            pass.paintOver(app.world, target, visible);
          }
          drawEmissiveSprites(sorted, drawer);
        }
      } finally {
        canvasDrawer?.endFrame();
      }
    }, devicePixelRatio: devicePixelRatio);
  }

  @override
  bool shouldRepaint(covariant _FledgeRenderPainter oldDelegate) => true;
}

/// Iterate every [ExtractedSprite] in [renderWorld], sort them into
/// draw order ([ExtractedSprite.sortByDrawOrder]: sort key, then the
/// unclamped precise sub-order, stable for full ties), group contiguous same-texture runs
/// into batches, and submit each batch to [drawer].
///
/// Exposed as a top-level function so `SpriteRenderNode` and a
/// widget-side painter can share the same batching logic. The
/// one-pass "contiguous same-texture run" strategy preserves the
/// sort order that [ExtractedSprite.sortKey] encodes (layer + Y
/// sub-order) while minimising draw calls: as long as consecutive
/// sprites share a texture, they collapse into one
/// `drawSpriteBatch` call.
///
/// [where], if given, draws only the sprites it accepts (e.g. the
/// emissive ones, after the view passes).
void renderSpritesToDrawer(
  RenderWorld renderWorld,
  SpriteDrawer drawer, {
  bool Function(ExtractedSprite sprite)? where,
}) => drawSortedSprites(sortedSprites(renderWorld), drawer, where: where);

/// Every [ExtractedSprite] in [renderWorld] in draw order
/// ([ExtractedSprite.sortByDrawOrder]). The list and the sort's scratch
/// space are kept per render world and reused, so a frame's sort allocates
/// nothing once they've grown; the list is valid until the next call for
/// the same render world.
List<ExtractedSprite> sortedSprites(RenderWorld renderWorld) {
  final buffers = _sortBuffers[renderWorld] ??= _SortBuffers();
  final sprites = buffers.sprites..clear();
  sprites.addAll(renderWorld.extractedSprites);
  ExtractedSprite.sortByDrawOrder(sprites, buffers.scratch);
  return sprites;
}

final Expando<_SortBuffers> _sortBuffers = Expando();

class _SortBuffers {
  final List<ExtractedSprite> sprites = [];
  final List<ExtractedSprite> scratch = [];
}

/// Draws [sorted] (already in draw order, see [sortedSprites]) through
/// [drawer], contiguous same-texture runs as one batch each; [where], if
/// given, draws only the sprites it accepts, keeping their order.
void drawSortedSprites(
  List<ExtractedSprite> sorted,
  SpriteDrawer drawer, {
  bool Function(ExtractedSprite sprite)? where,
}) {
  var i = 0;
  final n = sorted.length;
  while (i < n) {
    final first = sorted[i];
    if (where != null && !where(first)) {
      i++;
      continue;
    }
    final texture = first.texture;
    final batch = <BackendSpriteData>[];
    while (i < n) {
      final s = sorted[i];
      if (where != null && !where(s)) {
        i++;
        continue;
      }
      if (s.texture.id != texture.id) break;
      batch.add(_toBackendSprite(s));
      i++;
    }
    drawer.drawSpriteBatch(texture, batch);
  }
}

/// Draws the emissive sprites of [sorted] (in draw order) over the lit
/// scene. An [ExtractedSprite.occludable] one stays behind whatever stands
/// in front of it: an ordinary sprite later in the draw order that
/// overlaps it erases it there, in an offscreen layer (`BlendMode.dstOut`),
/// so a lit window never paints over someone walking past it. The rest
/// (markers, previews, overlays) then draw over everything. The layer is
/// opened on the canvas the drawer draws to ([CanvasSpriteDrawer.canvas]).
/// Only the canvas backend can erase; on any other, or outside the canvas
/// drawer's frame, every emissive sprite draws over everything.
void drawEmissiveSprites(List<ExtractedSprite> sorted, SpriteDrawer drawer) {
  final canvasDrawer = drawer is CanvasSpriteDrawer ? drawer : null;
  final canvas = canvasDrawer?.canvas;
  if (canvasDrawer == null || canvas == null) {
    drawSortedSprites(sorted, drawer, where: (s) => s.emissive);
    return;
  }
  _drawOccludableEmissive(sorted, canvasDrawer, canvas);
  drawSortedSprites(sorted, drawer, where: (s) => s.emissive && !s.occludable);
}

/// The occludable emissive sprites of [sorted], each erased where a later
/// ordinary sprite overlaps it ([drawEmissiveSprites]).
void _drawOccludableEmissive(
  List<ExtractedSprite> sorted,
  CanvasSpriteDrawer canvasDrawer,
  Canvas canvas,
) {
  final drawer = canvasDrawer;
  final lit = <Rect>[];
  final draw = <ExtractedSprite>[];
  Rect? litBounds;
  for (final s in sorted) {
    if (s.emissive && !s.occludable) continue;
    if (s.emissive) {
      final bounds = spriteWorldBounds(s);
      lit.add(bounds);
      litBounds = litBounds?.expandToInclude(bounds) ?? bounds;
      draw.add(s);
    } else if (litBounds != null) {
      final bounds = spriteWorldBounds(s);
      if (bounds.overlaps(litBounds) && lit.any(bounds.overlaps)) draw.add(s);
    }
  }
  if (draw.isEmpty) return;
  // Nothing in front of any of them: no layer needed.
  if (draw.length == lit.length) {
    drawSortedSprites(draw, drawer);
    return;
  }
  final paint = canvasDrawer.paint;
  final previous = paint.blendMode;
  // Only where the emissive sprites are: nothing outside it is drawn or
  // erased.
  canvas.saveLayer(litBounds, Paint());
  try {
    var i = 0;
    while (i < draw.length) {
      final emissive = draw[i].emissive;
      var j = i;
      while (j < draw.length && draw[j].emissive == emissive) {
        j++;
      }
      paint.blendMode = emissive ? previous : BlendMode.dstOut;
      drawSortedSprites(draw.sublist(i, j), drawer);
      i = j;
    }
  } finally {
    paint.blendMode = previous;
    canvas.restore();
  }
}

/// The world-space box [s] covers: its drawn rect (as [_toBackendSprite]
/// places it) through its transform. Allocates only the result: it runs
/// for many sprites a frame.
Rect spriteWorldBounds(ExtractedSprite s) {
  final w = s.size.x, h = s.size.y;
  final left = (0.5 - s.anchor.x) * w - w / 2;
  final top = (0.5 - s.anchor.y) * h - h / 2;
  final right = left + w, bottom = top + h;
  final m = s.transform.storage;
  final a = m[0], b = m[1], c = m[3], d = m[4], e = m[6], f = m[7];
  // The corners' extremes: each axis's minimum and maximum come from the
  // rect's edges independently.
  final x1 = a * left, x2 = a * right, x3 = c * top, x4 = c * bottom;
  final y1 = b * left, y2 = b * right, y3 = d * top, y4 = d * bottom;
  return Rect.fromLTRB(
    (x1 < x2 ? x1 : x2) + (x3 < x4 ? x3 : x4) + e,
    (y1 < y2 ? y1 : y2) + (y3 < y4 ? y3 : y4) + f,
    (x1 > x2 ? x1 : x2) + (x3 > x4 ? x3 : x4) + e,
    (y1 > y2 ? y1 : y2) + (y3 > y4 ? y3 : y4) + f,
  );
}

/// Build a [BackendSpriteData] from an [ExtractedSprite], mirroring
/// `SpriteBatchSystem`'s destination-rect + flip handling so the
/// widget path produces identical geometry to the render-graph
/// path.
BackendSpriteData _toBackendSprite(ExtractedSprite s) {
  // `anchor` is normalised in [0..1] and describes where inside the
  // sprite the entity's transform points at. Feet anchor (0.5, 1.0)
  // should place the entity at the sprite's BOTTOM edge, so the local
  // destRect must extend UPward by `size.y` from the entity position.
  // Hence `(0.5 - anchor) * size` instead of `(anchor - 0.5) * size`,
  // which was mirrored.
  final anchorOffsetX = (0.5 - s.anchor.x) * s.size.x;
  final anchorOffsetY = (0.5 - s.anchor.y) * s.size.y;
  final destRect = Rect.fromCenter(
    center: Offset(anchorOffsetX, anchorOffsetY),
    width: s.size.x,
    height: s.size.y,
  );

  // Skia's `drawRawAtlas` requires canonical source rects (L < R,
  // T < B), and the RSTransform path can't express a single-axis
  // mirror — a `-scos` degenerates to a 180° rotation. Instead of
  // inverting the srcRect, hand the flip flags to the backend; the
  // canvas drawer mirrors each flipped sprite in its local space
  // (about the anchor, along its own axes).
  return BackendSpriteData(
    sourceRect: s.sourceRect,
    destRect: destRect,
    transform: s.transform,
    color: s.color,
    flipFlags: s.flipFlags,
  );
}

/// Reserved texture id for a "solid colour" 1×1 white pixel that
/// callers register at startup via
/// [CanvasSpriteDrawer.registerTexture]. Games that only need
/// solid-colour rectangles (e.g. the Drifter demo) tint this pixel
/// via `Sprite.color`. Real texture ids start at 1.
const int kSolidColorTextureId = 0;

/// A [TextureHandle] pointing at the 1×1 solid-colour texture
/// convention. Combined with `Sprite.color` this replaces the
/// ad-hoc `Canvas.drawRect` / `drawCircle` calls a game would
/// otherwise need for solid-colour rendering.
const TextureHandle kSolidColorTexture = TextureHandle(
  id: kSolidColorTextureId,
  width: 1,
  height: 1,
);
