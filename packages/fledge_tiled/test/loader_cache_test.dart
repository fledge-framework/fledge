import 'package:fledge_render_2d/fledge_render_2d.dart' show TextureHandle;
import 'package:fledge_tiled/fledge_tiled.dart';
import 'package:flutter_test/flutter_test.dart';

String _tsx(String speed) =>
    '''<?xml version="1.0" encoding="UTF-8"?>
<tileset version="1.10" name="terrain" tilewidth="16" tileheight="16" tilecount="4" columns="2">
 <image source="terrain.png" width="32" height="32"/>
 <tile id="1"><properties><property name="speed" type="float" value="$speed"/></properties></tile>
</tileset>''';

const _tmx = '''<?xml version="1.0" encoding="UTF-8"?>
<map version="1.10" orientation="orthogonal" width="2" height="2" tilewidth="16" tileheight="16">
 <tileset firstgid="1" source="terrain.tsx"/>
 <layer id="1" name="ground" width="2" height="2"><data encoding="csv">1,2,2,1</data></layer>
</map>''';

void main() {
  setUp(AssetTilemapLoader.clearCache);

  AssetTilemapLoader loaderOf(String speed) => AssetTilemapLoader(
    loadStringContent: (path) async =>
        path.endsWith('.tsx') ? _tsx(speed) : _tmx,
  );
  var nextId = 1;
  Future<TextureHandle> texture(String path, int w, int h) async =>
      TextureHandle(id: nextId++, width: w, height: h);

  test('a second load of the same files reuses the parse but builds its '
      'own textures', () async {
    final first = await loaderOf('0.5').load('a/m.tmx', texture);
    final second = await loaderOf('0.5').load('a/m.tmx', texture);
    expect(identical(first.map, second.map), isTrue);
    expect(identical(first, second), isFalse);
    expect(
      first.tilesets.single.atlas.texture.id,
      isNot(second.tilesets.single.atlas.texture.id),
    );
    expect(second.tilesets.single.getProperties(1)!.getDouble('speed'), 0.5);
  });

  test(
    'a changed tileset file is read again, and clearCache forgets',
    () async {
      final first = await loaderOf('0.5').load('a/m.tmx', texture);
      final changed = await loaderOf('2').load('a/m.tmx', texture);
      expect(identical(first.map, changed.map), isFalse);
      expect(changed.tilesets.single.getProperties(1)!.getDouble('speed'), 2);
      // The earlier load keeps what it had.
      expect(first.tilesets.single.getProperties(1)!.getDouble('speed'), 0.5);
      AssetTilemapLoader.clearCache();
      final again = await loaderOf('2').load('a/m.tmx', texture);
      expect(identical(changed.map, again.map), isFalse);
    },
  );
}
