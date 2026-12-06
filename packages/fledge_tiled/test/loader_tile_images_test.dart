import 'package:fledge_render_2d/fledge_render_2d.dart' show TextureHandle;
import 'package:fledge_tiled/fledge_tiled.dart';
import 'package:flutter_test/flutter_test.dart';

// An image collection (each tile its own picture), shared by two maps.
const _props = '''<?xml version="1.0" encoding="UTF-8"?>
<tileset version="1.10" name="props" tilewidth="32" tileheight="32" tilecount="3" columns="0">
 <tile id="0"><image source="crate.png" width="32" height="32"/></tile>
 <tile id="1"><image source="lamp.png" width="16" height="48"/></tile>
 <tile id="2"><image source="rock.png" width="32" height="32"/></tile>
</tileset>''';

String _tmx(String name) =>
    '''<?xml version="1.0" encoding="UTF-8"?>
<map version="1.10" orientation="orthogonal" width="2" height="2" tilewidth="32" tileheight="32">
 <tileset firstgid="1" source="props.tsx"/>
 <objectgroup id="1" name="$name"/>
</map>''';

void main() {
  setUp(AssetTilemapLoader.clearCache);

  AssetTilemapLoader loader() => AssetTilemapLoader(
    loadStringContent: (path) async =>
        path.endsWith('.tsx') ? _props : _tmx(path.contains('a') ? 'a' : 'b'),
  );

  test('maps sharing a tileset ask the same texture loader for its images '
      'once', () async {
    final asked = <String>[];
    var nextId = 1;
    Future<TextureHandle> texture(String path, int w, int h) async {
      asked.add(path);
      return TextureHandle(id: nextId++, width: w, height: h);
    }

    final shared = loader();
    final a = await shared.load('maps/a.tmx', texture);
    final b = await shared.load('maps/b.tmx', texture);
    expect(asked, ['maps/crate.png', 'maps/lamp.png', 'maps/rock.png']);
    expect(b.tilesets.single.tileImages, a.tilesets.single.tileImages);
    expect(b.tilesets.single.tileImages[1]!.height, 48);
  });

  test(
    'another texture loader, or another loader, resolves them again',
    () async {
      var calls = 0;
      var nextId = 1;
      Future<TextureHandle> first(String path, int w, int h) async {
        calls++;
        return TextureHandle(id: nextId++, width: w, height: h);
      }

      Future<TextureHandle> second(String path, int w, int h) async {
        calls++;
        return TextureHandle(id: nextId++, width: w, height: h);
      }

      final shared = loader();
      final a = await shared.load('maps/a.tmx', first);
      final b = await shared.load('maps/b.tmx', second);
      expect(calls, 6);
      expect(
        b.tilesets.single.tileImages[0]!.id,
        isNot(a.tilesets.single.tileImages[0]!.id),
      );
      await loader().load('maps/a.tmx', first);
      expect(calls, 9);
    },
  );
}
