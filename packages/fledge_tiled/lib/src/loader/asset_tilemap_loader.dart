import 'dart:ui' show Offset, Rect;

import 'package:fledge_physics/fledge_physics.dart';
import 'package:fledge_render_2d/fledge_render_2d.dart'
    show TextureHandle, TextureAtlas, GridAtlasLayout;
import 'package:tiled/tiled.dart';
import 'package:xml/xml.dart';

import '../components/tilemap_animator.dart';
import '../properties/tiled_properties.dart';
import '../resources/tilemap_assets.dart';
import '../resources/tileset_registry.dart';
import '../terrain/wang_repair.dart';
import 'tilemap_loader.dart';

/// Parsed maps, by their TMX content: parsing a big map and its tilesets is
/// most of a load's cost, and the result is read-only once repaired, so a
/// second load of the same content in this process reuses it. A hit also
/// needs the TSX files the map names to be the ones it was parsed with.
final Map<String, _ParsedMap> _parsedMaps = {};

/// Parsed TSX documents, by their content (a tileset shared by many maps is
/// parsed once).
final Map<String, Parser> _parsersByContent = {};

/// What a tileset holds apart from its texture, by the content of its TSX
/// file (external tilesets) or its [Tileset] object (embedded ones), shared
/// by every load of it.
final Map<String, _TilesetData> _tilesetDataByContent = {};
final Expando<_TilesetData> _tilesetDataByTileset = Expando<_TilesetData>(
  'tileset data',
);

class _ParsedMap {
  _ParsedMap(this.map, this.tsx);
  final TiledMap map;
  final Map<String, String> tsx;
}

class _TilesetData {
  _TilesetData({
    required this.tileProperties,
    required this.animations,
    required this.collisionShapes,
    required this.tileClasses,
    required this.ySortSpans,
    required this.tileImagePaths,
  });
  final Map<int, TiledProperties> tileProperties;
  final Map<int, TileAnimation> animations;
  final Map<int, List<CollisionShape>> collisionShapes;
  final Map<int, String> tileClasses;
  final Map<int, Rect> ySortSpans;

  /// An image collection's tiles: local id to (path as written, width,
  /// height); the textures come from the caller's loader.
  final Map<int, (String, int, int)> tileImagePaths;
}

/// Loader for tilemaps bundled as Flutter assets or loaded from strings.
///
/// This loader parses TMX content and loads associated tilesets and textures.
///
/// Example:
/// ```dart
/// final loader = AssetTilemapLoader();
///
/// // Load from string content
/// final tmxContent = await rootBundle.loadString('assets/maps/level1.tmx');
/// final tilemap = await loader.loadFromString(
///   tmxContent,
///   'assets/maps/',
///   (path, w, h) async => await loadTexture(path),
///   (path) async => await rootBundle.loadString(path),
/// );
/// ```
class AssetTilemapLoader implements TilemapLoader {
  /// Prefix added to all asset paths.
  final String assetPrefix;

  /// Function to load string content from assets.
  final Future<String> Function(String path) loadStringContent;

  AssetTilemapLoader({this.assetPrefix = '', required this.loadStringContent});

  /// An image collection's tile textures as the texture loader resolved
  /// them, per texture loader, then per tileset (its shared data) and
  /// folder. Maps loaded through this loader that share a tileset ask the
  /// texture loader for its images once, not once per map: a props tileset
  /// of a thousand images used by fifty maps was fifty thousand awaited
  /// calls a boot. Kept per loader instance (handles belong to whoever
  /// registered them) and keyed by the texture loader's identity, so pass
  /// the same function to every load that should share them.
  final Expando<Map<_TilesetData, Map<String, Map<int, TextureHandle>>>>
  _tileImagesByLoader = Expando('tile images');

  @override
  Future<LoadedTilemap> load(String path, TextureLoader textureLoader) async {
    final fullPath = '$assetPrefix$path';
    final tmxContent = await loadStringContent(fullPath);
    final basePath = _getDirectory(fullPath);

    return loadFromString(
      tmxContent,
      basePath,
      textureLoader,
      (p) => loadStringContent(p),
      sourcePath: path,
    );
  }

  /// Loads a tilemap from TMX string content.
  ///
  /// Parameters:
  /// - [tmxContent]: The TMX file content as a string
  /// - [basePath]: Base path for resolving relative paths (tilesets, images)
  /// - [textureLoader]: Callback to load texture images
  /// - [tsxLoader]: Callback to load external TSX files
  /// - [sourcePath]: Original source path for reloading
  Future<LoadedTilemap> loadFromString(
    String tmxContent,
    String basePath,
    TextureLoader textureLoader,
    Future<String> Function(String path) tsxLoader, {
    String sourcePath = '',
  }) async {
    // Pre-load all TSX files referenced in the TMX and expose them through a
    // ParserProvider so that `TiledMap.parseTmx` can resolve external tilesets
    // synchronously.
    final provider = await _loadTsxProvider(tmxContent, basePath, tsxLoader);

    // Parse the TMX file (or take the parse of the same content and
    // tilesets: nothing writes to a map once it is loaded).
    final cached = _parsedMaps[tmxContent];
    final TiledMap tiledMap;
    if (cached != null && _sameContents(cached.tsx, provider._contents)) {
      tiledMap = cached.map;
    } else {
      tiledMap = TiledMap.parseTmx(tmxContent, providers: [provider]);
      repairWangTiles(tiledMap, tmxContent, provider._contents);
      _parsedMaps[tmxContent] = _ParsedMap(
        tiledMap,
        Map.of(provider._contents),
      );
    }

    // Load all tilesets
    final loadedTilesets = <LoadedTileset>[];
    final animations = <int, TileAnimation>{};

    for (final tileset in tiledMap.tilesets) {
      final loaded = await _loadTileset(
        tileset,
        basePath,
        textureLoader,
        provider,
      );
      loadedTilesets.add(loaded);

      // Extract animations with global IDs
      for (final entry in loaded.animations.entries) {
        final gid = entry.key + loaded.firstGid;
        animations[gid] = entry.value;
      }
    }

    return LoadedTilemap(
      map: tiledMap,
      tilesets: loadedTilesets,
      animations: animations,
      sourcePath: sourcePath,
    );
  }

  Future<LoadedTileset> _loadTileset(
    Tileset tileset,
    String basePath,
    TextureLoader textureLoader,
    _FledgeTsxProvider provider,
  ) async {
    // An external tileset's images are relative to its own file, which can
    // be in another folder than the map.
    final tilesetDir = tileset.source == null
        ? basePath
        : _getDirectory(_resolvePath(basePath, tileset.source!));

    // Determine image path and dimensions
    String? imagePath;
    int imageWidth = 0;
    int imageHeight = 0;

    if (tileset.image != null) {
      imagePath = _resolvePath(tilesetDir, tileset.image!.source!);
      imageWidth = tileset.image!.width ?? 0;
      imageHeight = tileset.image!.height ?? 0;
    }

    // Get tileset dimensions with defaults
    final tileWidth = tileset.tileWidth ?? 0;
    final tileHeight = tileset.tileHeight ?? 0;
    final columns = tileset.columns ?? 1;
    final tileCount = tileset.tileCount ?? 0;

    // Load texture if we have an image
    TextureHandle? texture;
    if (imagePath != null) {
      // Calculate dimensions if not provided
      if (imageWidth == 0 && columns > 0) {
        imageWidth = columns * tileWidth;
      }
      if (imageHeight == 0 && columns > 0 && tileCount > 0) {
        final rows = (tileCount + columns - 1) ~/ columns;
        imageHeight = rows * tileHeight;
      }

      texture = await textureLoader(imagePath, imageWidth, imageHeight);
    } else {
      // An image collection has no single image: each tile has its own.
      texture = kNoTilesetImageTexture;
    }

    // Create the texture atlas
    final atlas = TextureAtlas(
      texture: texture,
      layout: GridAtlasLayout(
        textureWidth: texture.width,
        textureHeight: texture.height,
        columns: columns > 0 ? columns : 1,
        rows: tileCount > 0 && columns > 0
            ? (tileCount + columns - 1) ~/ columns
            : 1,
        tileWidth: tileWidth,
        tileHeight: tileHeight,
        paddingX: tileset.spacing,
        paddingY: tileset.spacing,
        offsetX: tileset.margin,
        offsetY: tileset.margin,
      ),
    );

    // The tileset's tiles apart from its texture, computed once per tileset
    // content (it's the same for every map and every load that uses it).
    final content = tileset.source == null
        ? null
        : provider._contents[tileset.source!];
    final data = content != null
        ? (_tilesetDataByContent[content] ??= _readTiles(tileset))
        : (_tilesetDataByTileset[tileset] ??= _readTiles(tileset));
    final byDir = (_tileImagesByLoader[textureLoader] ??= Map.identity())
        .putIfAbsent(data, () => {});
    var tileImages = byDir[tilesetDir];
    if (tileImages == null) {
      final resolved = <int, TextureHandle>{};
      for (final MapEntry(key: localId, value: (path, w, h))
          in data.tileImagePaths.entries) {
        resolved[localId] = await textureLoader(
          _resolvePath(tilesetDir, path),
          w,
          h,
        );
      }
      tileImages = byDir[tilesetDir] = Map.unmodifiable(resolved);
    }

    return LoadedTileset(
      source: tileset.source ?? '',
      name: tileset.name ?? '',
      firstGid: tileset.firstGid ?? 1,
      tileWidth: tileWidth,
      tileHeight: tileHeight,
      columns: columns > 0 ? columns : 1,
      tileCount: tileCount > 0 ? tileCount : 1,
      spacing: tileset.spacing,
      margin: tileset.margin,
      atlas: atlas,
      tileProperties: data.tileProperties,
      animations: data.animations,
      collisionShapes: data.collisionShapes,
      tileImages: tileImages,
      tileClasses: data.tileClasses,
      ySortSpans: data.ySortSpans,
      tileOffset: Offset(
        (tileset.tileOffset?.x ?? 0).toDouble(),
        (tileset.tileOffset?.y ?? 0).toDouble(),
      ),
    );
  }

  /// [tileset]'s properties, animations, collision, classes and y-sort
  /// spans, as read-only maps (they're shared between loads).
  _TilesetData _readTiles(Tileset tileset) {
    final tileWidth = tileset.tileWidth ?? 0;
    final tileHeight = tileset.tileHeight ?? 0;
    final tileProperties = <int, TiledProperties>{};
    final tileAnimations = <int, TileAnimation>{};
    final collisionShapes = <int, List<CollisionShape>>{};
    final tileImagePaths = <int, (String, int, int)>{};
    final tileClasses = <int, String>{};

    for (final tile in tileset.tiles) {
      final localId = tile.localId;

      // Image-collection tilesets: each tile is its own image.
      final image = tile.image;
      if (tileset.image == null && image?.source != null) {
        tileImagePaths[localId] = (
          image!.source!,
          image.width ?? 0,
          image.height ?? 0,
        );
      }

      final tileClass = tile.type;
      if (tileClass != null && tileClass.isNotEmpty) {
        tileClasses[localId] = tileClass;
      }

      // Properties
      if (tile.properties.isNotEmpty) {
        tileProperties[localId] = TiledProperties.fromCustomProperties(
          tile.properties,
        );
      }

      // Animation
      if (tile.animation.isNotEmpty) {
        tileAnimations[localId] = TileAnimation(
          frames: tile.animation
              .map(
                (frame) => TileAnimationFrame(
                  tileId: frame.tileId,
                  duration: frame.duration / 1000.0,
                ),
              )
              .toList(),
        );
      }

      // Collision (from objectGroup)
      if (tile.objectGroup != null && tile.objectGroup is ObjectGroup) {
        final shapes = <CollisionShape>[];
        final objectGroup = tile.objectGroup as ObjectGroup;
        for (final obj in objectGroup.objects) {
          shapes.addAll(_parseCollisionObject(obj));
        }
        if (shapes.isNotEmpty) {
          collisionShapes[localId] = shapes;
        }
      }
    }

    // Tiles drawn with characters (`y_sort`): the span whose bottom is
    // their line (`LoadedTileset.ySortSpans`).
    final ySortSpans = <int, Rect>{};
    for (final MapEntry(key: localId, value: props) in tileProperties.entries) {
      if (!(props.getBool('y_sort') ?? false)) continue;
      final sortY = props.getDouble('sort_y');
      final shapes = collisionShapes[localId] ?? const <CollisionShape>[];
      ySortSpans[localId] = sortY != null
          ? Rect.fromLTRB(0, sortY, tileWidth.toDouble(), sortY)
          : shapes.isEmpty
          ? Rect.fromLTWH(0, 0, tileWidth.toDouble(), tileHeight.toDouble())
          : shapes
                .map((shape) => shape.bounds)
                .reduce((a, b) => a.expandToInclude(b));
    }

    return _TilesetData(
      tileProperties: Map.unmodifiable(tileProperties),
      animations: Map.unmodifiable(tileAnimations),
      collisionShapes: Map.unmodifiable(collisionShapes),
      tileClasses: Map.unmodifiable(tileClasses),
      ySortSpans: Map.unmodifiable(ySortSpans),
      tileImagePaths: Map.unmodifiable(tileImagePaths),
    );
  }

  /// Forgets every parsed map and tileset this process holds: for a test
  /// that changes the files a path names, or a game that is done loading.
  static void clearCache() {
    _parsedMaps.clear();
    _parsersByContent.clear();
    _tilesetDataByContent.clear();
  }

  /// Pre-loads all TSX files referenced in the TMX content and wraps them in a
  /// [ParserProvider] keyed by the source path exactly as it appears in the
  /// map (paths are always relative to the map file — see [ParserProvider]).
  Future<_FledgeTsxProvider> _loadTsxProvider(
    String tmxContent,
    String basePath,
    Future<String> Function(String path) loadString,
  ) async {
    // Parse the TMX to find tileset sources.
    final doc = XmlDocument.parse(tmxContent);
    final tilesetElements = doc.rootElement.findElements('tileset');

    final contents = <String, String>{};

    for (final element in tilesetElements) {
      final source = element.getAttribute('source');
      if (source == null) continue;

      final tsxPath = _resolvePath(basePath, source);

      // Read every time: a path can name other content in another bundle,
      // and the parse caches below are keyed by content.
      final content = await loadString(tsxPath);
      contents[source] = content;
    }

    return _FledgeTsxProvider(contents);
  }

  List<CollisionShape> _parseCollisionObject(TiledObject obj) {
    if (obj.isPolygon && obj.polygon.isNotEmpty) {
      return [
        PolygonShape(
          points: obj.polygon.map((p) => Offset(p.x, p.y)).toList(),
          offsetX: obj.x,
          offsetY: obj.y,
        ),
      ];
    } else if (obj.isPolyline && obj.polyline.isNotEmpty) {
      return [
        PolylineShape(
          points: obj.polyline.map((p) => Offset(p.x, p.y)).toList(),
          offsetX: obj.x,
          offsetY: obj.y,
        ),
      ];
    } else if (obj.isEllipse) {
      return [EllipseShape.fromBounds(obj.x, obj.y, obj.width, obj.height)];
    } else if (obj.isPoint) {
      return [PointShape(x: obj.x, y: obj.y)];
    } else {
      // Default to rectangle
      return [
        RectangleShape(
          x: obj.x,
          y: obj.y,
          width: obj.width,
          height: obj.height,
          rotation: obj.rotation,
        ),
      ];
    }
  }

  String _getDirectory(String path) {
    final lastSlash = path.lastIndexOf('/');
    if (lastSlash == -1) return '';
    return path.substring(0, lastSlash + 1);
  }

  /// [relativePath] against [basePath] (a directory ending in `/`), with
  /// `.` and `..` segments resolved: Flutter asset keys are plain paths, so
  /// `assets/maps/../art/a.png` must become `assets/art/a.png`.
  String _resolvePath(String basePath, String relativePath) {
    final joined = relativePath.startsWith('/')
        ? relativePath
        : '$basePath$relativePath';
    return normalizeAssetPath(joined);
  }
}

/// [ParserProvider] that serves pre-loaded external tileset (TSX) content.
///
/// The provider is populated up-front with a map of `source` path (exactly as
/// written in the TMX, i.e. relative to the map file) to the TSX content.
/// Parsed [Parser]s are cached per-path so subsequent lookups reuse them.
class _FledgeTsxProvider implements ParserProvider {
  final Map<String, String> _contents;
  final Map<String, Parser> _parserCache = {};

  _FledgeTsxProvider(this._contents);

  @override
  bool canProvide(String path) => _contents.containsKey(path);

  @override
  Parser getSource(String path) {
    final content = _contents[path]!;
    return _parserCache[path] ??= _parsersByContent[content] ??=
        Parser.fromString(content);
  }
}

/// [path] with `.` and `..` segments resolved and repeated slashes
/// collapsed; a `..` above the start of a relative path is kept.
String normalizeAssetPath(String path) {
  final absolute = path.startsWith('/');
  final out = <String>[];
  for (final segment in path.split('/')) {
    if (segment.isEmpty || segment == '.') continue;
    if (segment == '..' && out.isNotEmpty && out.last != '..') {
      out.removeLast();
    } else if (segment == '..' && absolute) {
      continue;
    } else {
      out.add(segment);
    }
  }
  return '${absolute ? '/' : ''}${out.join('/')}';
}

bool _sameContents(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) return false;
  for (final MapEntry(:key, :value) in a.entries) {
    if (b[key] != value) return false;
  }
  return true;
}
