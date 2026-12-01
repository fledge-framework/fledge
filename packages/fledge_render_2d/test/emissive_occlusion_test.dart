import 'dart:ui' as ui show BlendMode;
import 'dart:ui'
    show Canvas, Color, Image, ImageByteFormat, Paint, PictureRecorder, Rect;

import 'package:fledge_ecs/fledge_ecs.dart' show Entity;
import 'package:fledge_render_2d/fledge_render_2d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart';

Future<Image> _white() async {
  final recorder = PictureRecorder();
  Canvas(recorder).drawRect(
    const Rect.fromLTWH(0, 0, 1, 1),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  return recorder.endRecording().toImage(1, 1);
}

ExtractedSprite _sprite(
  double x,
  int color,
  int order, {
  bool emissive = false,
  bool occludable = false,
}) => ExtractedSprite(
  entity: Entity.placeholder,
  texture: kSolidColorTexture,
  sourceRect: const Rect.fromLTWH(0, 0, 1, 1),
  transform: Matrix3(1, 0, 0, 0, 1, 0, x, 4, 1),
  color: Color(color),
  sortKey: order,
  anchor: Vector2(0.5, 0.5),
  size: Vector2(8, 8),
  emissive: emissive,
  occludable: occludable,
);

void main() {
  Future<Color Function(int, int)> render(List<ExtractedSprite> sorted) async {
    final drawer = CanvasSpriteDrawer()
      ..registerTexture(kSolidColorTexture, await _white());
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    drawer.beginFrame(canvas);
    drawSortedSprites(sorted, drawer, where: (s) => !s.emissive);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 16, 8),
      Paint()..color = const Color(0xFF000000),
    );
    drawEmissiveSprites(sorted, drawer);
    drawer.endFrame();
    final image = await recorder.endRecording().toImage(16, 8);
    final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
    return (x, y) {
      final i = (y * 16 + x) * 4;
      return Color.fromARGB(
        bytes.getUint8(i + 3),
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    };
  }

  test(
    'an emissive marker that is not occludable draws over everything, '
    'even a sprite later in the draw order (an overlay, a preview)',
    () async {
      final at = await render([
        _sprite(4, 0xFF00FF00, 0, emissive: true),
        _sprite(10, 0xFFFF0000, 1),
      ]);
      expect(at(2, 4), const Color(0xFF00FF00));
      expect(at(7, 4), const Color(0xFF00FF00));
    },
  );

  test('an occludable emissive sprite stays behind an ordinary one drawn in '
      'front of it (a lit window behind someone walking past), and lit where '
      'nothing covers it', () async {
    final drawer = CanvasSpriteDrawer()
      ..registerTexture(kSolidColorTexture, await _white());
    // A lit green sprite (a window) and, later in the draw order, a red one
    // in front of it that half covers it.
    final window = _sprite(4, 0xFF00FF00, 0, emissive: true, occludable: true);
    final walker = _sprite(10, 0xFFFF0000, 1);
    final sorted = [window, walker];

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    drawer.beginFrame(canvas);
    // The ordinary sprites, then the night over them (all dark), then the
    // emissive ones: the view's order.
    drawSortedSprites(sorted, drawer, where: (s) => !s.emissive);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 16, 8),
      Paint()..color = const Color(0xFF000000),
    );
    drawEmissiveSprites(sorted, drawer);
    drawer.endFrame();
    final image = await recorder.endRecording().toImage(16, 8);
    final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
    Color at(int x, int y) {
      final i = (y * 16 + x) * 4;
      return Color.fromARGB(
        bytes.getUint8(i + 3),
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    }

    // Uncovered: lit.
    expect(at(2, 4), const Color(0xFF00FF00));
    // Behind the red sprite: the night, not the window.
    expect(at(7, 4), const Color(0xFF000000));
    // The drawer's paint is left as it was.
    expect(drawer.paint.blendMode, ui.BlendMode.srcOver);
  });

  test('on a backend that cannot erase the emissive sprites draw over '
      'everything, as before', () {
    final drawn = <int>[];
    final log = _Log(drawn);
    drawEmissiveSprites([
      _sprite(4, 0xFF00FF00, 0, emissive: true, occludable: true),
      _sprite(10, 0xFFFF0000, 1),
    ], log);
    expect(drawn, [0xFF00FF00]);
  });
}

class _Log implements SpriteDrawer {
  _Log(this.drawn);
  final List<int> drawn;
  @override
  void drawSpriteBatch(TextureHandle texture, List<BackendSpriteData> batch) {
    for (final s in batch) {
      drawn.add(s.color.toARGB32());
    }
  }
}
