import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gamepads/gamepads.dart';

import 'gamepad_source.dart';

/// Which of a [PreferredGamepadSource]'s two sources a pad belongs to.
enum PadSide { primary, fallback }

/// Two [GamepadSource]s with one live at a time: the [primary] while it has
/// a pad connected, else the [fallback].
///
/// For input that can arrive twice. Steam Input, say, reads a pad through its
/// own API (the primary), while the same pad also shows up through the
/// operating system as an emulated one (the fallback): taking both would
/// press every button twice. Here only the live side's events, connections
/// and pad list get through, so `InputWidget` sees one source.
///
/// The plugin's event classes carry no side, so the side is kept by **pad
/// id**: an id belongs to the side it was first seen from ([sideOf]). Ids
/// from the two sides must differ; if one arrives from both, the first owner
/// keeps it and the other side's input for it is dropped.
///
/// When the live side changes, every pad `InputWidget` was told about on the
/// side being dropped gets a `disconnected` event (so nothing it held stays
/// held), then every connected pad of the side taking over gets a
/// `connected` one.
///
/// A side's pads are known from its connection events, its events and its
/// [list], so a side that announces its pads (as the primary must) is
/// counted from the first.
class PreferredGamepadSource
    implements GamepadSource, StandardKeysGamepadSource {
  PreferredGamepadSource(this.primary, this.fallback) {
    _subscribe(PadSide.primary, primary);
    _subscribe(PadSide.fallback, fallback);
  }

  final GamepadSource primary;
  final GamepadSource fallback;

  final _events = StreamController<GamepadEvent>.broadcast();
  final _connections = StreamController<GamepadConnectionEvent>.broadcast();
  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// Which side each pad id was first seen from.
  final Map<String, PadSide> _owner = {};

  /// The pads each side has connected, by id.
  final Map<PadSide, Set<String>> _connected = {
    PadSide.primary: <String>{},
    PadSide.fallback: <String>{},
  };

  /// The last name each pad was given.
  final Map<String, String> _names = {};

  /// The pad ids the live consumer has been told of (events, connections or
  /// the list): the ones to disconnect when their side goes quiet.
  final Set<String> _known = {};

  final Set<String> _clashed = {};
  PadSide _live = PadSide.fallback;
  bool _disposed = false;

  /// The side whose input is passed on now.
  PadSide get live => _live;

  /// The side pad [id] belongs to, or null if neither has shown it.
  PadSide? sideOf(String id) => _owner[id];

  GamepadSource _source(PadSide side) =>
      side == PadSide.primary ? primary : fallback;

  void _subscribe(PadSide side, GamepadSource source) {
    _subscriptions
      ..add(source.events.listen((e) => _onEvent(side, e)))
      ..add(source.connections.listen((e) => _onConnection(side, e)));
  }

  /// Records [id] as [side]'s; false if the other side owns it.
  bool _claim(PadSide side, String id) {
    final owner = _owner.putIfAbsent(id, () => side);
    if (owner == side) return true;
    if (_clashed.add(id)) {
      debugPrint(
        'Gamepad id "$id" comes from both sources; '
        'the ${owner.name} one keeps it.',
      );
    }
    return false;
  }

  void _onEvent(PadSide side, GamepadEvent event) {
    if (_disposed || !_claim(side, event.gamepadId)) return;
    // Input from a pad means it is there.
    if (_connected[side]!.add(event.gamepadId)) _reconcile();
    if (side != _live) return;
    _known.add(event.gamepadId);
    _events.add(event);
  }

  void _onConnection(PadSide side, GamepadConnectionEvent event) {
    if (_disposed || !_claim(side, event.gamepadId)) return;
    final id = event.gamepadId;
    if (event.type == GamepadConnectionEventType.connected) {
      _connected[side]!.add(id);
      if (event.name.isNotEmpty) _names[id] = event.name;
    } else {
      _connected[side]!.remove(id);
    }
    // A switch sends its own events (which cover this pad); otherwise the
    // live side's is passed on as it is.
    if (_reconcile() || side != _live) return;
    if (event.type == GamepadConnectionEventType.connected) {
      _known.add(id);
    } else {
      _known.remove(id);
    }
    _connections.add(event);
  }

  /// Works out which side is live; on a change, lets the dropped side's pads
  /// go and brings the other's in. True if the side changed.
  bool _reconcile() {
    final next = _connected[PadSide.primary]!.isNotEmpty
        ? PadSide.primary
        : PadSide.fallback;
    if (next == _live) return false;
    final dropped = _live;
    _live = next;
    for (final id in [..._known]) {
      if (_owner[id] != dropped) continue;
      _known.remove(id);
      _connections.add(
        GamepadConnectionEvent(
          gamepadId: id,
          name: '',
          type: GamepadConnectionEventType.disconnected,
        ),
      );
    }
    for (final id in _connected[next]!) {
      _known.add(id);
      _connections.add(
        GamepadConnectionEvent(
          gamepadId: id,
          name: _names[id] ?? id,
          type: GamepadConnectionEventType.connected,
        ),
      );
    }
    return true;
  }

  @override
  Stream<GamepadEvent> get events => _events.stream;

  @override
  Stream<GamepadConnectionEvent> get connections => _connections.stream;

  /// The live side's pads. Both sides are asked, so each one's pads are
  /// known (and the live side can change), but only the live side's are
  /// returned: a silent pad listed would be marked connected.
  @override
  Future<List<GamepadInfo>> list() async {
    final lists = <PadSide, List<GamepadInfo>>{};
    for (final side in PadSide.values) {
      try {
        lists[side] = await _source(side).list();
      } catch (e) {
        debugPrint('Gamepads unavailable (${side.name}): $e');
        lists[side] = const [];
      }
    }
    if (_disposed) return const [];
    for (final side in PadSide.values) {
      final ids = <String>{};
      for (final pad in lists[side]!) {
        if (!_claim(side, pad.id)) continue;
        ids.add(pad.id);
        _names[pad.id] = pad.name;
      }
      // What the side's list says is what it has, whatever its events said.
      _connected[side]!
        ..clear()
        ..addAll(ids);
    }
    _reconcile();
    final result = [
      for (final pad in lists[_live]!)
        if (_owner[pad.id] == _live) pad,
    ];
    _known.addAll(result.map((p) => p.id));
    return result;
  }

  @override
  Future<bool> rumble(
    String id, {
    double low = 0,
    double high = 0,
    Duration duration = const Duration(milliseconds: 120),
  }) async {
    final side = _owner[id];
    if (side == null || side != _live) return false;
    return _source(side).rumble(id, low: low, high: high, duration: duration);
  }

  @override
  Future<bool> stopRumble(String id) async {
    final side = _owner[id];
    if (side == null || side != _live) return false;
    return _source(side).stopRumble(id);
  }

  @override
  bool usesStandardKeys(String gamepadId) {
    final side = _owner[gamepadId];
    if (side == null) return false;
    final Object source = _source(side);
    return source is StandardKeysGamepadSource &&
        source.usesStandardKeys(gamepadId);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_events.close());
    unawaited(_connections.close());
    primary.dispose();
    fallback.dispose();
  }
}
