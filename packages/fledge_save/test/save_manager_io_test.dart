import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:fledge_save/fledge_save.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _Player with Saveable {
  String name;
  int gold;
  _Player({this.name = '', this.gold = 0});

  @override
  String get saveKey => 'player';

  @override
  Map<String, dynamic> toSaveJson() => {'name': name, 'gold': gold};

  @override
  void loadFromSaveJson(Map<String, dynamic> json) {
    name = json['name'] as String;
    gold = json['gold'] as int;
  }
}

/// Hands out its live list, as the README's `Inventory` does.
class _Bag with Saveable {
  final List<String> items = [];

  @override
  String get saveKey => 'bag';

  @override
  Map<String, dynamic> toSaveJson() => {'items': items};

  @override
  void loadFromSaveJson(Map<String, dynamic> json) => items
    ..clear()
    ..addAll((json['items'] as List).cast<String>());
}

/// A long-played colony's worth of state (about 1.5 MB of indented JSON),
/// built fresh by every [toSaveJson] the way a game's resources build it.
class _Colony with Saveable {
  int sol = 1;

  @override
  String get saveKey => 'colony';

  @override
  Map<String, dynamic> toSaveJson() => {
    'sol': sol,
    for (var s = 0; s < 40; s++)
      'section_$s': {
        'tiles': [
          for (var i = 0; i < 300; i++)
            {
              'x': i % 97,
              'y': i ~/ 97 + s,
              'kind': 'rock_${(i * 7 + s) % 13}',
              'hp': (i % 5) * 1.5,
              'tags': ['a${i % 3}', 'b'],
            },
        ],
        'notes': [for (var i = 0; i < 30; i++) 'A note about thing $i, $s'],
        'counts': {for (var i = 0; i < 75; i++) 'item_$i': i * s},
      },
  };

  @override
  void loadFromSaveJson(Map<String, dynamic> json) => sol = json['sol'] as int;
}

/// The longest the event loop goes without a turn until [until] completes,
/// in microseconds: the longest synchronous stretch on this isolate. A
/// zero-duration timer goes through the event queue; a periodic 1 ms timer
/// can't measure this, as it fires only every 15.6 ms on Windows.
Future<int> longestStall(Future<void> until) async {
  final since = Stopwatch()..start();
  var worst = 0;
  var done = false;
  void turn() {
    final gap = since.elapsedMicroseconds;
    if (gap > worst) worst = gap;
    since.reset();
    if (!done) Timer.run(turn);
  }

  Timer.run(turn);
  await until;
  done = true;
  return worst > since.elapsedMicroseconds ? worst : since.elapsedMicroseconds;
}

/// Something JSON can't encode.
class _Broken with Saveable {
  bool broken = true;

  @override
  String get saveKey => 'broken';

  @override
  Map<String, dynamic> toSaveJson() => {'value': broken ? Object() : 1};

  @override
  void loadFromSaveJson(Map<String, dynamic> json) {}
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fledge_save_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String saveDirPath() => p.join(tempDir.path, 'game');

  SaveConfig config({
    int formatVersion = 1,
    Map<int, SaveMigration> migrations = const {},
    bool keepBackup = false,
  }) => SaveConfig(
    gameDirectory: 'game',
    baseDirectory: tempDir.path,
    formatVersion: formatVersion,
    migrations: migrations,
    keepBackup: keepBackup,
  );

  /// Write a raw save file into the save directory.
  Future<void> writeRaw(String fileName, Map<String, dynamic> data) async {
    final dir = Directory(saveDirPath());
    await dir.create(recursive: true);
    await File(p.join(dir.path, fileName)).writeAsString(jsonEncode(data));
  }

  Map<String, dynamic> readRaw(String fileName) =>
      jsonDecode(File(p.join(saveDirPath(), fileName)).readAsStringSync())
          as Map<String, dynamic>;

  World worldWith(_Player player) => World()..insertResource(player);

  group('Migrations', () {
    test('applies a v1 -> v2 -> v3 chain in order', () async {
      await writeRaw('save.json', {
        'version': 1,
        'metadata': {'m': 1},
        'resources': {
          'player': {'playerName': 'Ada'},
        },
      });

      final calls = <int>[];
      final manager = SaveManager(
        config: config(
          formatVersion: 3,
          migrations: {
            1: (data) {
              calls.add(1);
              expect(data['version'], 1);
              final player =
                  (data['resources'] as Map<String, dynamic>)['player']
                      as Map<String, dynamic>;
              player['name'] = player.remove('playerName');
              return data;
            },
            2: (data) {
              calls.add(2);
              expect(data['version'], 2);
              final player =
                  (data['resources'] as Map<String, dynamic>)['player']
                      as Map<String, dynamic>;
              player['gold'] = 50;
              return data;
            },
          },
        ),
      );

      final player = _Player();
      final metadata = await manager.load(worldWith(player));

      expect(calls, [1, 2]);
      expect(metadata, {'m': 1});
      expect(player.name, 'Ada');
      expect(player.gold, 50);
    });

    test('missing step fails the load and leaves resources alone', () async {
      await writeRaw('save.json', {
        'version': 1,
        'resources': {
          'player': {'name': 'Ada', 'gold': 1},
        },
      });

      final manager = SaveManager(
        config: config(
          formatVersion: 3,
          migrations: {1: (data) => data}, // no step from 2
        ),
      );

      final player = _Player(name: 'untouched', gold: 7);
      expect(await manager.load(worldWith(player)), isNull);
      expect(player.name, 'untouched');
      expect(player.gold, 7);
    });

    test('empty migrations loads older files as-is', () async {
      await writeRaw('save.json', {
        'version': 1,
        'metadata': {'ok': true},
        'resources': {
          'player': {'name': 'Old', 'gold': 3},
        },
      });

      final manager = SaveManager(config: config(formatVersion: 4));
      final player = _Player();
      expect(await manager.load(worldWith(player)), {'ok': true});
      expect(player.name, 'Old');
      expect(player.gold, 3);
    });

    test(
      'files with no version load as-is when migrations are empty',
      () async {
        await writeRaw('save.json', {
          'metadata': {'ok': true},
          'resources': {
            'player': {'name': 'Ancient', 'gold': 1},
          },
        });

        final player = _Player();
        final manager = SaveManager(config: config(formatVersion: 2));
        expect(await manager.load(worldWith(player)), {'ok': true});
        expect(player.name, 'Ancient');
      },
    );

    test('refuses files from a newer format version', () async {
      await writeRaw('save.json', {
        'version': 5,
        'resources': {
          'player': {'name': 'Future', 'gold': 1},
        },
      });

      final manager = SaveManager(config: config(formatVersion: 2));
      final player = _Player(name: 'untouched');
      expect(await manager.load(worldWith(player)), isNull);
      expect(player.name, 'untouched');
    });
  });

  group('Backups and atomic writes', () {
    test('two saves keep current + backup with correct contents', () async {
      final player = _Player(name: 'Ada', gold: 1);
      final world = worldWith(player);
      final manager = SaveManager(config: config(keepBackup: true));

      expect(await manager.save(world), isTrue);
      expect(await manager.hasBackup(), isFalse);

      player.gold = 2;
      expect(await manager.save(world), isTrue);

      final current = readRaw('save.json');
      final backup = readRaw('save.backup.json');
      expect((current['resources'] as Map)['player'], {
        'name': 'Ada',
        'gold': 2,
      });
      expect((backup['resources'] as Map)['player'], {
        'name': 'Ada',
        'gold': 1,
      });
      expect(await manager.hasBackup(), isTrue);
      expect(File(p.join(saveDirPath(), 'save.json.tmp')).existsSync(), false);
    });

    test('no backup is written when keepBackup is false', () async {
      final world = worldWith(_Player(name: 'Ada'));
      final manager = SaveManager(config: config());

      await manager.save(world);
      await manager.save(world);

      expect(await manager.hasSaveFile(), isTrue);
      expect(await manager.hasBackup(), isFalse);
    });

    test('load(fromBackup: true) restores the previous save', () async {
      final player = _Player(name: 'Ada', gold: 1);
      final world = worldWith(player);
      final manager = SaveManager(config: config(keepBackup: true));

      await manager.save(world, metadata: {'n': 1});
      player.gold = 2;
      await manager.save(world, metadata: {'n': 2});

      player.gold = 0;
      expect(await manager.load(world, fromBackup: true), {'n': 1});
      expect(player.gold, 1);

      expect(await manager.load(world), {'n': 2});
      expect(player.gold, 2);
    });

    test(
      'load(fromBackup: true) returns null when there is no backup',
      () async {
        final world = worldWith(_Player(name: 'Ada'));
        final manager = SaveManager(config: config(keepBackup: true));
        await manager.save(world);

        expect(await manager.load(world, fromBackup: true), isNull);
      },
    );

    test('stale .tmp is ignored: current loads and it is not a slot', () async {
      await writeRaw('save.json', {
        'version': 1,
        'timestamp': DateTime(2024).toIso8601String(),
        'resources': {
          'player': {'name': 'Good', 'gold': 9},
        },
      });
      // Simulate a crash mid-write: a truncated temp file next to the save.
      await File(p.join(saveDirPath(), 'save.json.tmp'))
          .writeAsString('{"version": 1, "resou');

      final manager = SaveManager(config: config(keepBackup: true));
      final player = _Player();
      expect(await manager.load(worldWith(player)), isNull); // no metadata
      expect(player.name, 'Good');
      expect(player.gold, 9);

      final slots = await manager.listSaveSlots();
      expect(slots.map((s) => s.slotName), ['save']);
    });

    test('backup files are not listed as slots', () async {
      final world = worldWith(_Player(name: 'Ada'));
      final manager = SaveManager(config: config(keepBackup: true));
      await manager.save(world, slotName: 'slot1');
      await manager.save(world, slotName: 'slot1');
      await manager.save(world, slotName: 'slot2');

      expect(await manager.hasBackup('slot1'), isTrue);
      final names = (await manager.listSaveSlots())
          .map((s) => s.slotName)
          .toSet();
      expect(names, {'slot1', 'slot2'});
    });

    test('save creates the directory without initialize()', () async {
      final manager = SaveManager(config: config());
      expect(Directory(saveDirPath()).existsSync(), isFalse);

      expect(await manager.save(worldWith(_Player(name: 'Ada'))), isTrue);
      expect(Directory(saveDirPath()).existsSync(), isTrue);
      expect(await manager.hasSaveFile(), isTrue);
      expect(manager.isInitialized, isFalse);
    });

    test('deleteSave removes current, backup and temp files', () async {
      final world = worldWith(_Player(name: 'Ada'));
      final manager = SaveManager(config: config(keepBackup: true));
      await manager.save(world);
      await manager.save(world);
      await File(p.join(saveDirPath(), 'save.json.tmp')).writeAsString('x');

      expect(await manager.deleteSave(), isTrue);
      expect(await manager.hasSaveFile(), isFalse);
      expect(await manager.hasBackup(), isFalse);
      expect(File(p.join(saveDirPath(), 'save.json.tmp')).existsSync(), false);
      expect(await manager.listSaveSlots(), isEmpty);
    });
  });
  group('Audit regressions', () {
    test('saves to one slot queue up and the last one asked wins', () async {
      final player = _Player(name: 'Ada', gold: 1);
      final world = worldWith(player);
      final manager = SaveManager(config: config(keepBackup: true));
      final first = manager.save(world);
      player.gold = 2;
      final second = manager.save(world);
      expect(await first, isTrue);
      expect(await second, isTrue);
      expect((readRaw('save.json')['resources'] as Map)['player']['gold'], 2);
      expect(
        (readRaw('save.backup.json')['resources'] as Map)['player']['gold'],
        1,
      );
    });

    test('a slot left with only its backup still loads', () async {
      final world = worldWith(_Player(name: 'Ada', gold: 7));
      final manager = SaveManager(config: config(keepBackup: true));
      await manager.save(world);
      await manager.save(world);
      File(p.join(saveDirPath(), 'save.json')).deleteSync();
      final loaded = _Player();
      expect(await manager.load(worldWith(loaded)), isNull); // no metadata
      expect(loaded.gold, 7);
    });

    test('a slot left with a finished temp file loads from it', () async {
      await writeRaw('save.json.tmp', {
        'version': 1,
        'resources': {
          'player': {'name': 'Bo', 'gold': 3},
        },
      });
      final loaded = _Player();
      await SaveManager(config: config()).load(worldWith(loaded));
      expect(loaded.name, 'Bo');
    });

    test(
      'the slot list stays right after a save without a full re-read',
      () async {
        final manager = SaveManager(config: config());
        expect(await manager.listSaveSlots(), isEmpty);
        await manager.save(worldWith(_Player()), slotName: 'a');
        await manager.save(worldWith(_Player()), slotName: 'b');
        final names = (await manager.listSaveSlots()).map((s) => s.slotName);
        expect(names.toSet(), {'a', 'b'});
      },
    );
  });

  group('Saving beside the frames', () {
    File saveFile([String slot = 'save']) =>
        File(p.join(saveDirPath(), '$slot.json'));

    test('save returns before anything is written', () async {
      final manager = SaveManager(config: config());
      var finished = false;
      final saving = manager
          .save(worldWith(_Player(name: 'Ada')))
          .whenComplete(() => finished = true);
      expect(finished, isFalse);
      expect(saveFile().existsSync(), isFalse);
      expect(await saving, isTrue);
      expect(saveFile().existsSync(), isTrue);
    });

    test('the file holds the world as it was when save was called', () async {
      final player = _Player(name: 'Ada', gold: 1);
      final bag = _Bag()..items.add('seed');
      final world = World()
        ..insertResource(player)
        ..insertResource(bag);
      final manager = SaveManager(config: config());
      final saving = manager.save(world, metadata: {'sol': 1});
      // What later frames do while it's encoded and written, the list
      // toSaveJson handed out included.
      player.gold = 99;
      bag.items
        ..clear()
        ..add('changed');
      expect(await saving, isTrue);
      final saved = readRaw('save.json');
      expect((saved['resources'] as Map)['player'], {'name': 'Ada', 'gold': 1});
      expect((saved['resources'] as Map)['bag'], {
        'items': ['seed'],
      });
      expect(saved['metadata'], {'sol': 1});
    });

    test('the file is indented JSON, as before', () async {
      final manager = SaveManager(config: config());
      await manager.save(worldWith(_Player(name: 'Ada', gold: 3)));
      final text = saveFile().readAsStringSync();
      expect(
        text,
        const JsonEncoder.withIndent('  ').convert(jsonDecode(text)),
      );
    });

    test('a load of the slot waits for its save to be written', () async {
      final manager = SaveManager(config: config());
      unawaited(manager.save(worldWith(_Player(name: 'Ada', gold: 5))));
      final loaded = _Player();
      await manager.load(worldWith(loaded));
      expect(loaded.gold, 5);
    });

    test('a delete of the slot waits for its save, which stays gone', () async {
      final manager = SaveManager(config: config(keepBackup: true));
      await manager.save(worldWith(_Player(name: 'Ada')));
      unawaited(manager.save(worldWith(_Player(name: 'Ada', gold: 2))));
      expect(await manager.deleteSave(), isTrue);
      await manager.idle;
      expect(saveFile().existsSync(), isFalse);
      expect(await manager.hasBackup(), isFalse);
      expect(await manager.listSaveSlots(), isEmpty);
    });

    test('idle waits for every save in flight', () async {
      final manager = SaveManager(config: config());
      final world = worldWith(_Player(name: 'Ada'));
      unawaited(manager.save(world, slotName: 'a'));
      unawaited(manager.save(world, slotName: 'b'));
      unawaited(manager.save(world, slotName: 'a'));
      await manager.idle;
      expect(saveFile('a').existsSync(), isTrue);
      expect(saveFile('b').existsSync(), isTrue);
      expect(File('${saveFile('a').path}.tmp').existsSync(), isFalse);
      await manager.idle; // nothing in flight: completes at once
    });

    test('the slot list includes a save still being written', () async {
      final manager = SaveManager(config: config());
      expect(await manager.listSaveSlots(), isEmpty);
      unawaited(
        manager.save(worldWith(_Player()), slotName: 'a', metadata: {'n': 1}),
      );
      final slots = await manager.listSaveSlots();
      expect(slots.single.slotName, 'a');
      expect(slots.single.metadata, {'n': 1});
    });

    test('the slot list keeps the metadata as it was saved', () async {
      final manager = SaveManager(config: config());
      expect(await manager.listSaveSlots(), isEmpty);
      final metadata = <String, dynamic>{
        'n': 1,
        'look': {'hair': 'short'},
      };
      final saving = manager.save(worldWith(_Player()), metadata: metadata);
      metadata['n'] = 2;
      (metadata['look'] as Map)['hair'] = 'long';
      await saving;
      expect((await manager.listSaveSlots()).single.metadata, {
        'n': 1,
        'look': {'hair': 'short'},
      });
    });

    test('a save that cannot be encoded fails and leaves the file', () async {
      final broken = _Broken()..broken = false;
      final world = World()..insertResource(broken);
      final manager = SaveManager(config: config(keepBackup: true));
      expect(await manager.save(world, metadata: {'n': 1}), isTrue);
      broken.broken = true;
      expect(await manager.save(world, metadata: {'n': 2}), isFalse);
      expect(readRaw('save.json')['metadata'], {'n': 1});
      expect(File('${saveFile().path}.tmp').existsSync(), isFalse);
      // The slot isn't stuck: the next save goes through.
      broken.broken = false;
      expect(await manager.save(world, metadata: {'n': 3}), isTrue);
      expect(readRaw('save.json')['metadata'], {'n': 3});
    });

    test('a large save is encoded and written off the main isolate', () async {
      final colony = _Colony();
      final world = World()..insertResource(colony);
      final manager = SaveManager(config: config(keepBackup: true));
      // Twice first, so the measured save copies a backup too and no code
      // runs for the first time in it.
      expect(await manager.save(world), isTrue);
      expect(await manager.save(world), isTrue);

      // What encoding it on this isolate costs (what save used to do).
      final snapshot = {
        'resources': {'colony': colony.toSaveJson()},
      };
      int timeEncoding() {
        final sw = Stopwatch()..start();
        JsonUtf8Encoder('  ').convert(snapshot);
        return sw.elapsedMicroseconds;
      }

      final encodeTimes = [for (var i = 0; i < 3; i++) timeEncoding()]..sort();
      final encodeOnMain = encodeTimes[1];

      // The best of a few saves: on a shared CI runner any one of them can
      // be stalled by the OS or by a GC pause (the encoder's isolate shares
      // this heap), but encoding on this isolate would stall every one of
      // them for about encodeOnMain.
      final stalls = <int>[];
      for (var sol = 2; sol <= 4; sol++) {
        colony.sol = sol;
        final saving = manager.save(world);
        // From here on: the encoding, the temp file, the backup, the rename.
        stalls.add(await longestStall(saving));
        expect(await saving, isTrue);
      }
      stalls.sort();
      expect(
        stalls.first,
        lessThan(encodeOnMain ~/ 4),
        reason:
            'longest stalls $stalls us beside the saves; encoding on this '
            'isolate takes $encodeOnMain us',
      );

      // Byte for byte what the indented encoder writes, and the colony.
      final bytes = saveFile().readAsBytesSync();
      final saved = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      expect(bytes, JsonUtf8Encoder('  ').convert(saved));
      expect(bytes.length, greaterThan(1000000));
      expect((saved['resources'] as Map)['colony'], colony.toSaveJson());
      expect(readRaw('save.backup.json')['resources']['colony']['sol'], 3);
    });
  });
}
