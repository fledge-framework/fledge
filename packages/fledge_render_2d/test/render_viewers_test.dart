import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:fledge_render_2d/fledge_render_2d.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// An app with one sprite, extracting as [RenderPlugin] is told to.
App _app({required bool onlyWhenViewed}) {
  final app = App()
    ..addPlugin(RenderPlugin(extractOnlyWhenViewed: onlyWhenViewed));
  app.addSystem(TransformPropagateSystem(), schedule: Schedules.preUpdate);
  app.world.getResource<Extractors>()!.register(SpriteExtractor());
  app.world.spawn()
    ..insert(Transform2D.from(0, 0))
    ..insert(GlobalTransform2D())
    ..insert(Sprite(texture: const TextureHandle(id: 1, width: 8, height: 8)));
  return app;
}

int _extracted(App app) =>
    app.world.getResource<RenderWorld>()!.extractedSprites.length;

Widget _view(App app) => Directionality(
  textDirection: TextDirection.ltr,
  child: FledgeRenderView(app: app),
);

void main() {
  test(
    'by default the render world is built every frame, viewed or not',
    () async {
      final app = _app(onlyWhenViewed: false);
      await app.tick();
      expect(_extracted(app), 1);
      expect(app.world.getResource<RenderViewers>()!.count, 0);
    },
  );

  test(
    'extractOnlyWhenViewed skips extraction while no view is attached',
    () async {
      final app = _app(onlyWhenViewed: true);
      await app.tick();
      expect(_extracted(app), 0);
    },
  );

  testWidgets('a mounted view counts itself in, and extraction runs', (
    tester,
  ) async {
    final app = _app(onlyWhenViewed: true);
    await tester.pumpWidget(_view(app));
    final viewers = app.world.getResource<RenderViewers>()!;
    expect(viewers.count, 1);
    await tester.runAsync(app.tick);
    expect(_extracted(app), 1);

    // Taken off screen: extraction stops, the last frame stays.
    await tester.pumpWidget(const SizedBox());
    expect(viewers.count, 0);
    app.world.spawn()
      ..insert(Transform2D.from(4, 4))
      ..insert(GlobalTransform2D())
      ..insert(
        Sprite(texture: const TextureHandle(id: 1, width: 8, height: 8)),
      );
    await tester.runAsync(app.tick);
    expect(_extracted(app), 1);
  });

  testWidgets('a view given another app moves its count over', (tester) async {
    final a = _app(onlyWhenViewed: true);
    final b = _app(onlyWhenViewed: true);
    await tester.pumpWidget(_view(a));
    await tester.pumpWidget(_view(b));
    expect(a.world.getResource<RenderViewers>()!.count, 0);
    expect(b.world.getResource<RenderViewers>()!.count, 1);
  });
}
