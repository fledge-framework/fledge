import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../config/save_config.dart';
import '../entities/saved_components.dart';
import '../traits/saveable.dart';

const _logName = 'fledge_save';
const _saveSuffix = '.json';
const _backupSuffix = '.backup.json';
const _tempSuffix = '.tmp';

/// Resource managing save/load operations.
///
/// Aggregates state from all [Saveable] resources and handles file I/O.
/// Save files are stored in the application documents directory, or in
/// [SaveConfig.baseDirectory] when set.
///
/// ## Save Flow
///
/// The save system uses a request pattern to bridge ECS and async I/O:
///
/// 1. ECS system sets [saveRequested] when trigger occurs (e.g., sleep, checkpoint)
/// 2. Flutter widget layer checks [saveRequested] in game loop
/// 3. Widget clears the request and calls [save] with current World
///
/// [save] reads the world synchronously, when it's called; encoding and
/// writing happen beside the frames. The frame driver doesn't need to await
/// it: later frames can't change what's written, and every later [save],
/// [load] or [deleteSave] of the slot waits for it ([idle] waits for all).
///
/// ## Usage
///
/// ```dart
/// // In ECS system (synchronous)
/// final saveManager = world.getResource<SaveManager>();
/// saveManager?.requestSave(metadata: {'playerX': 100, 'playerY': 200});
///
/// // In Flutter game loop (async)
/// if (saveManager.saveRequested) {
///   final metadata = saveManager.pendingMetadata;
///   saveManager.clearSaveRequest();
///   // Not awaited: the frames carry on while it's written.
///   unawaited(saveManager.save(world, slotName: 'slot1', metadata: metadata));
/// }
/// ```
class SaveManager {
  final SaveConfig config;

  /// Component types saved on entities marked with [SaveId].
  ///
  /// Register a type once (e.g. in a plugin's `build`); every entity that
  /// carries a [SaveId] then has those components saved under its id, in
  /// the save file's `entities` section.
  final SavedComponents components = SavedComponents();

  /// The entities the last successful [load] spawned because no entity
  /// carried their [SaveId] yet. Games attach the components that aren't
  /// saved (sprites, colliders) to these.
  List<Entity> lastSpawned = const [];

  /// The [SaveId]s the last successful [load] restored, spawned or not.
  List<String> lastLoadedIds = const [];

  /// Whether save file existence has been checked.
  bool _initialized = false;

  /// Cached list of available save slots.
  List<SaveSlotInfo>? _cachedSlots;

  /// Whether a save was requested (set by ECS, consumed by Flutter).
  bool saveRequested = false;

  /// Metadata to include with the requested save.
  ///
  /// Game-specific data like player position, current scene, etc.
  Map<String, dynamic>? pendingMetadata;

  /// Creates a save manager with the given configuration.
  SaveManager({this.config = const SaveConfig.defaults()});

  /// Whether the manager has been initialized.
  bool get isInitialized => _initialized;

  /// Request a save with optional metadata.
  ///
  /// Called by ECS systems. The actual save is performed asynchronously
  /// by the Flutter layer when it processes the request.
  void requestSave({Map<String, dynamic>? metadata}) {
    saveRequested = true;
    pendingMetadata = metadata;
  }

  /// Clear save request after processing.
  void clearSaveRequest() {
    saveRequested = false;
    pendingMetadata = null;
  }

  /// Initialize the save manager.
  ///
  /// Creates the save directory and caches slot information. Optional:
  /// [save], [load] and [listSaveSlots] work without it (the directory is
  /// created on first save). Call it at startup if you want the slot list
  /// warmed up front.
  Future<void> initialize() async {
    if (_initialized) return;

    await _ensureSaveDirectory();
    await _refreshSlotCache();
    _initialized = true;
  }

  /// Check if a save file exists for the given slot.
  Future<bool> hasSaveFile([String? slotName]) async {
    final slot = slotName ?? config.defaultSlot;
    final file = await _getSaveFile(slot);
    return file.exists();
  }

  /// Check if a backup file (`<slot>.backup.json`) exists for the given slot.
  ///
  /// Backups are only written when [SaveConfig.keepBackup] is true.
  Future<bool> hasBackup([String? slotName]) async {
    final slot = slotName ?? config.defaultSlot;
    final file = await _getBackupFile(slot);
    return file.exists();
  }

  /// List all available save slots.
  ///
  /// Returns cached information if available, otherwise reads from disk.
  /// Backup (`.backup.json`) and temporary (`.tmp`) files are not slots.
  /// Saves still being written finish first, so they're listed.
  Future<List<SaveSlotInfo>> listSaveSlots() async {
    await idle;
    if (_cachedSlots == null) {
      await _refreshSlotCache();
    }
    return List.unmodifiable(_cachedSlots ?? []);
  }

  /// Save the current game state.
  ///
  /// Collects data from all [Saveable] resources and writes to disk.
  /// Returns true if save was successful.
  ///
  /// The world is read synchronously, before this returns, and the data is
  /// copied at once into a background isolate that encodes it. So the file
  /// holds the state at the moment of the call, whatever later frames
  /// change while it's encoded and written, and the frame that asked for
  /// the save pays only for the reading and that copy (about as long as the
  /// reading), not the encoding or the file I/O: a frame driver can leave
  /// the returned future unawaited.
  ///
  /// The write is crash-safe: data goes to `<slot>.json.tmp` first (flushed),
  /// and is then renamed over `<slot>.json`, so an interrupted save never
  /// leaves a truncated current file. When [SaveConfig.keepBackup] is true
  /// the previous `<slot>.json` is copied to `<slot>.backup.json` first
  /// (copied, not moved, so there's always a whole `<slot>.json` on disk).
  /// Saves, loads and deletes of one slot run in the order they were called,
  /// never interleaved; [idle] completes once every one has finished.
  ///
  /// [world] - The ECS world containing saveable resources
  /// [slotName] - Save slot identifier (uses default if not specified)
  /// [metadata] - Optional game-specific data (player position, etc.)
  Future<bool> save(
    World world, {
    String? slotName,
    Map<String, dynamic>? metadata,
  }) async {
    final slot = slotName ?? config.defaultSlot;
    // Everything up to the first await runs synchronously: the world is read
    // and its data handed to the encoder (which copies it) right now.
    final SaveSlotInfo info;
    final Future<Uint8List?> encoded;
    try {
      final saveData = _collectSaveData(world, metadata);
      // The slot list's copy of the metadata, detached from the caller's.
      info = _slotInfo(slot, {
        ...saveData,
        'metadata': _copyJson(saveData['metadata']),
      });
      encoded = _encodeInBackground(saveData).then<Uint8List?>(
        (bytes) => bytes,
        onError: (Object e, StackTrace st) {
          _logSaveFailure(slot, e, st);
          return null;
        },
      );
    } catch (e, st) {
      _logSaveFailure(slot, e, st);
      return false;
    }
    return _inOrder(slot, () => _write(slot, info, encoded));
  }

  /// Completes once every save, load and delete called so far has finished
  /// (at once if none is in flight). Await it before the process exits, or
  /// before reading save files some other way.
  Future<void> get idle async {
    while (_queue.isNotEmpty) {
      await Future.wait(_queue.values.toList());
    }
  }

  /// The last operation queued on each slot ([_inOrder]); it never fails.
  final Map<String, Future<void>> _queue = {};

  /// Runs [operation] once every save, load and delete of [slot] called
  /// before it has finished. The queueing happens synchronously, at the call.
  Future<T> _inOrder<T>(String slot, Future<T> Function() operation) async {
    final previous = _queue[slot];
    final finished = Completer<void>();
    final tail = finished.future;
    _queue[slot] = tail;
    try {
      if (previous != null) await previous;
      return await operation();
    } finally {
      finished.complete();
      if (identical(_queue[slot], tail)) _queue.remove(slot);
    }
  }

  Future<bool> _write(
    String slot,
    SaveSlotInfo info,
    Future<Uint8List?> encoded,
  ) async {
    final bytes = await encoded;
    if (bytes == null) return false;
    try {
      await _ensureSaveDirectory();
      final file = await _getSaveFile(slot);
      final tmp = await _getTempFile(slot);

      await tmp.writeAsBytes(bytes, flush: true);

      if (config.keepBackup && await file.exists()) {
        final backup = await _getBackupFile(slot);
        await file.copy(backup.path);
      }

      // Atomic replace: a crash leaves either the old file or the new one.
      await tmp.rename(file.path);

      _updateSlotCache(info);

      return true;
    } catch (e, st) {
      _logSaveFailure(slot, e, st);
      return false;
    }
  }

  void _logSaveFailure(String slot, Object error, StackTrace stackTrace) {
    developer.log(
      'Failed to save slot "$slot"',
      name: _logName,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Load game state from a save file.
  ///
  /// Applies any [SaveConfig.migrations] needed to bring an older file up
  /// to [SaveConfig.formatVersion], then restores data to all [Saveable]
  /// resources. Returns the metadata from the save, or null if the load
  /// failed — the file is missing or unreadable, it was written by a newer
  /// format version, or a migration step is missing — or if the save was
  /// written without metadata. On failure no resource is touched.
  ///
  /// A save of the slot still being written finishes first.
  ///
  /// [world] - The ECS world containing saveable resources
  /// [slotName] - Save slot to load (uses default if not specified)
  /// [fromBackup] - Load `<slot>.backup.json` instead of `<slot>.json`
  Future<Map<String, dynamic>?> load(
    World world, {
    String? slotName,
    bool fromBackup = false,
  }) {
    final slot = slotName ?? config.defaultSlot;
    return _inOrder(slot, () => _load(world, slot, fromBackup));
  }

  Future<Map<String, dynamic>?> _load(
    World world,
    String slot,
    bool fromBackup,
  ) async {
    try {
      var file = fromBackup
          ? await _getBackupFile(slot)
          : await _getSaveFile(slot);

      if (!await file.exists()) {
        // A save interrupted by older versions of this manager (which moved
        // the file to the backup before renaming the new one in) can leave
        // only the backup or a finished temp file. Recover from those.
        if (fromBackup) return null;
        final recovered = await _recover(slot);
        if (recovered == null) return null;
        file = recovered;
      }

      final json = await file.readAsString();
      final saveData = _migrate(
        jsonDecode(json) as Map<String, dynamic>,
        file.path,
      );
      if (saveData == null) return null;

      return _restoreSaveData(world, saveData);
    } catch (e, st) {
      developer.log(
        'Failed to load slot "$slot"${fromBackup ? ' (backup)' : ''}',
        name: _logName,
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// The file to load for [slot] when `<slot>.json` is missing: a temp file
  /// that parses (the save finished writing it), else the backup.
  Future<File?> _recover(String slot) async {
    final tmp = await _getTempFile(slot);
    if (await tmp.exists()) {
      try {
        jsonDecode(await tmp.readAsString());
        developer.log(
          'Recovering slot "$slot" from its temp file',
          name: _logName,
        );
        return tmp;
      } catch (_) {
        // Truncated: fall through to the backup.
      }
    }
    final backup = await _getBackupFile(slot);
    if (await backup.exists()) {
      developer.log('Recovering slot "$slot" from its backup', name: _logName);
      return backup;
    }
    return null;
  }

  /// Bring [saveData] up to [SaveConfig.formatVersion].
  ///
  /// Returns null (and logs) if the file is too new or a step is missing.
  Map<String, dynamic>? _migrate(Map<String, dynamic> saveData, String path) {
    final fileVersion = saveData['version'] as int? ?? 0;

    if (fileVersion > config.formatVersion) {
      developer.log(
        'Refusing to load $path: file version $fileVersion is newer than '
        'supported format version ${config.formatVersion}',
        name: _logName,
      );
      return null;
    }

    // Backward compatibility: with no migrations registered, older files
    // load as-is (pre-migration behavior).
    if (config.migrations.isEmpty) return saveData;

    var data = saveData;
    for (var v = fileVersion; v < config.formatVersion; v++) {
      final step = config.migrations[v];
      if (step == null) {
        developer.log(
          'Cannot load $path: no migration registered from version $v to '
          '${v + 1} (file version $fileVersion, format version '
          '${config.formatVersion})',
          name: _logName,
        );
        return null;
      }
      data = Map<String, dynamic>.of(step(data));
      data['version'] = v + 1;
    }
    return data;
  }

  /// Delete a save file, along with its backup and any leftover temp file.
  ///
  /// Returns true if deletion was successful or file didn't exist. A save
  /// of the slot still being written finishes first.
  Future<bool> deleteSave([String? slotName]) {
    final slot = slotName ?? config.defaultSlot;
    return _inOrder(slot, () => _delete(slot));
  }

  Future<bool> _delete(String slot) async {
    try {
      for (final file in [
        await _getSaveFile(slot),
        await _getBackupFile(slot),
        await _getTempFile(slot),
      ]) {
        if (await file.exists()) {
          await file.delete();
        }
      }

      // Refresh cache
      await _refreshSlotCache();

      return true;
    } catch (e, st) {
      developer.log(
        'Failed to delete slot "$slot"',
        name: _logName,
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  /// Get the save directory path.
  Future<Directory> _getSaveDirectory() async {
    final base =
        config.baseDirectory ?? (await getApplicationDocumentsDirectory()).path;
    return Directory(p.join(base, config.gameDirectory));
  }

  /// Get the save file for a slot.
  Future<File> _getSaveFile(String slotName) async {
    final saveDir = await _getSaveDirectory();
    return File(p.join(saveDir.path, '$slotName$_saveSuffix'));
  }

  /// Get the backup file for a slot.
  Future<File> _getBackupFile(String slotName) async {
    final saveDir = await _getSaveDirectory();
    return File(p.join(saveDir.path, '$slotName$_backupSuffix'));
  }

  /// Get the in-progress temp file for a slot.
  Future<File> _getTempFile(String slotName) async {
    final saveDir = await _getSaveDirectory();
    return File(p.join(saveDir.path, '$slotName$_saveSuffix$_tempSuffix'));
  }

  /// Ensure the save directory exists.
  Future<void> _ensureSaveDirectory() async {
    final saveDir = await _getSaveDirectory();
    if (!await saveDir.exists()) {
      await saveDir.create(recursive: true);
    }
  }

  /// Refresh the cached list of save slots.
  Future<void> _refreshSlotCache() async {
    final slots = <SaveSlotInfo>[];
    final saveDir = await _getSaveDirectory();

    if (!await saveDir.exists()) {
      _cachedSlots = slots;
      return;
    }

    await for (final entity in saveDir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!name.endsWith(_saveSuffix) ||
          name.endsWith(_backupSuffix) ||
          name.endsWith(_tempSuffix)) {
        continue;
      }

      try {
        final content = await entity.readAsString();
        final data = jsonDecode(content) as Map<String, dynamic>;

        final slotName = name.substring(0, name.length - _saveSuffix.length);

        slots.add(_slotInfo(slotName, data));
      } catch (e, st) {
        // Skip corrupted save files
        developer.log(
          'Skipping unreadable save file ${entity.path}',
          name: _logName,
          error: e,
          stackTrace: st,
        );
      }
    }

    // Sort by timestamp (newest first)
    slots.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _cachedSlots = slots;
  }

  /// What the slot list says of a save file's [data].
  SaveSlotInfo _slotInfo(String slot, Map<String, dynamic> data) =>
      SaveSlotInfo(
        slotName: slot,
        timestamp:
            DateTime.tryParse(data['timestamp'] as String? ?? '') ??
            DateTime.now(),
        formatVersion: data['version'] as int? ?? 0,
        metadata: data['metadata'] as Map<String, dynamic>? ?? {},
      );

  /// Put a slot's fresh [info] in the cache without re-reading every file.
  void _updateSlotCache(SaveSlotInfo info) {
    final slots = _cachedSlots;
    if (slots == null) return; // read in full on the next listing
    _cachedSlots = [
      for (final s in slots)
        if (s.slotName != info.slotName) s,
      info,
    ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  /// Collect all saveable data from resources.
  Map<String, dynamic> _collectSaveData(
    World world,
    Map<String, dynamic>? metadata,
  ) {
    final resourceData = <String, dynamic>{};

    // Find all Saveable resources
    for (final resource in getSaveableResources(world)) {
      resourceData[resource.saveKey] = resource.toSaveJson();
    }

    return {
      'version': config.formatVersion,
      'timestamp': DateTime.now().toIso8601String(),
      'metadata': ?metadata,
      'resources': resourceData,
      if (!components.isEmpty) 'entities': components.collect(world),
    };
  }

  /// Restore save data to resources.
  ///
  /// Returns the metadata from the save.
  Map<String, dynamic>? _restoreSaveData(
    World world,
    Map<String, dynamic> saveData,
  ) {
    final resourceData = saveData['resources'] as Map<String, dynamic>? ?? {};

    // Restore each Saveable resource
    for (final resource in getSaveableResources(world)) {
      final data = resourceData[resource.saveKey] as Map<String, dynamic>?;
      if (data != null) {
        resource.loadFromSaveJson(data);
      }
    }

    // Restore saved entities
    final entityData = saveData['entities'] as Map<String, dynamic>?;
    lastSpawned = entityData == null
        ? const []
        : components.restore(world, entityData);
    lastLoadedIds = entityData == null
        ? const []
        : List.unmodifiable(entityData.keys);

    return saveData['metadata'] as Map<String, dynamic>?;
  }

  /// Get all Saveable resources.
  ///
  /// Default implementation auto-discovers any resource in [world] that
  /// mixes in [Saveable]. Override in subclasses to merge with manually
  /// registered saveables (see [SaveManagerWithSaveables]).
  Iterable<Saveable> getSaveableResources(World world) {
    return world.resourcesOfType<Saveable>();
  }
}

/// Encodes a save in a background isolate. The data is copied into the
/// isolate as it's spawned, synchronously, before this returns, so later
/// changes to the world can't reach the file; the bytes come back without a
/// copy (`Isolate.exit`). A top-level function, so the closure captures only
/// [data].
Future<Uint8List> _encodeInBackground(Map<String, dynamic> data) =>
    Isolate.run(() => _encode(data), debugName: 'fledge_save encode');

Uint8List _encode(Map<String, dynamic> data) {
  final bytes = JsonUtf8Encoder('  ').convert(data);
  return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
}

/// A copy of JSON-like [value] sharing no maps or lists with it.
Object? _copyJson(Object? value) => switch (value) {
  Map() => <String, dynamic>{
    for (final MapEntry(:key, :value) in value.entries)
      key as String: _copyJson(value),
  },
  List() => [for (final item in value) _copyJson(item)],
  _ => value,
};
