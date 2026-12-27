import 'dart:async';

import 'package:gamepads/gamepads.dart';

import '../device/gamepad_family.dart';

/// A connected gamepad as its source reports it.
class GamepadInfo {
  const GamepadInfo({
    required this.id,
    required this.name,
    this.vendorId,
    this.productId,
    this.family,
  });

  /// The source's opaque id for the pad; the `gamepadId` of its events.
  final String id;

  /// A user-facing, platform-dependent name ("Xbox Wireless Controller").
  final String name;

  /// The USB vendor and product ids, where the platform exposes them (not
  /// on macOS or iOS).
  final int? vendorId;
  final int? productId;

  /// The pad's family where the source knows it for sure (Steam Input knows
  /// the real controller type behind its virtual pad). Null leaves it to
  /// [detectGamepadFamily], which guesses from [name] and [vendorId].
  final GamepadFamily? family;

  @override
  String toString() => 'GamepadInfo($id, $name)';
}

/// Where gamepad input comes from: the `gamepads` plugin by default
/// ([PluginGamepadSource]), or a fake in tests. `InputWidget` reads it.
abstract class GamepadSource {
  /// Button and axis events, as they happen.
  Stream<GamepadEvent> get events;

  /// Pads being connected and disconnected.
  Stream<GamepadConnectionEvent> get connections;

  /// The pads connected now.
  Future<List<GamepadInfo>> list();

  /// Plays a dual-motor vibration on pad [id] (motor strengths 0 to 1).
  /// False where the pad or platform can't.
  Future<bool> rumble(
    String id, {
    double low = 0,
    double high = 0,
    Duration duration = const Duration(milliseconds: 120),
  });

  /// Stops pad [id] vibrating.
  Future<bool> stopRumble(String id);

  /// Releases whatever the source holds.
  void dispose() {}
}

/// A [GamepadSource] some of whose pads already speak the standard keys
/// (`a`, `left_stick_x`, …, with stick Y positive down), whatever the
/// platform. `InputWidget` records those pads' events as they are, skipping
/// the per-platform normalizer, so one event means the same thing on every
/// operating system.
///
/// A separate interface so a source that doesn't need it (the plugin, a
/// test fake) stays as it is.
abstract interface class StandardKeysGamepadSource {
  /// Whether pad [gamepadId]'s events are already in standard keys. False
  /// for an unknown id: its events are normalized as usual.
  bool usesStandardKeys(String gamepadId);
}

/// The `gamepads` plugin as a [GamepadSource].
class PluginGamepadSource implements GamepadSource {
  /// The plugin's controller objects, kept for rumble; each listens to its
  /// pad's events, so they're disposed when replaced or no longer needed.
  final Map<String, GamepadController> _controllers = {};

  Future<Duration?>? _rumbleWarmUp;

  /// How long the platform took to bring its rumble support up (see
  /// [list]), once it has: null when no pad has been listed yet or the
  /// platform call failed. A game can await it on its loading screen and
  /// log the time. Never completes with an error.
  Future<Duration?> get rumbleWarmUp => _rumbleWarmUp ?? Future.value();

  @override
  Stream<GamepadEvent> get events => Gamepads.events;

  @override
  Stream<GamepadConnectionEvent> get connections => Gamepads.connectionEvents;

  /// The pads connected now.
  ///
  /// The first time a pad is listed, the platform's rumble support is
  /// brought up too (a fire-and-forget `hasRumble`). On Windows the
  /// `gamepads` plugin creates its GameInput rumble object lazily, on the
  /// platform thread, at the first rumble call, and that blocking device
  /// enumeration stalls the game's first vibration (a hitch at the first
  /// tool strike). Doing it here, while the game is still loading, moves
  /// the cost out of play. A pad plugged in later warms it on connect.
  @override
  Future<List<GamepadInfo>> list() async {
    final controllers = await Gamepads.list();
    for (final old in _controllers.values) {
      unawaited(old.dispose());
    }
    _controllers
      ..clear()
      ..addEntries(controllers.map((c) => MapEntry(c.id, c)));
    if (_rumbleWarmUp == null && controllers.isNotEmpty) {
      _rumbleWarmUp = _warmUpRumble(controllers.first);
    }
    return [
      for (final c in controllers)
        GamepadInfo(
          id: c.id,
          name: c.name,
          vendorId: c.vendorId,
          productId: c.productId,
        ),
    ];
  }

  Future<Duration?> _warmUpRumble(GamepadController pad) async {
    final clock = Stopwatch()..start();
    try {
      await pad.hasRumble();
      return clock.elapsed;
    } catch (_) {
      // Only a warm-up: a platform without rumble answers false or throws,
      // and the real calls report their own failures.
      return null;
    }
  }

  @override
  Future<bool> rumble(
    String id, {
    double low = 0,
    double high = 0,
    Duration duration = const Duration(milliseconds: 120),
  }) async {
    final controller = _controllers[id];
    if (controller == null) return false;
    return controller.rumble(
      lowFrequency: low.clamp(0, 1),
      highFrequency: high.clamp(0, 1),
      duration: duration,
    );
  }

  @override
  Future<bool> stopRumble(String id) async =>
      await _controllers[id]?.stopRumble() ?? false;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      unawaited(controller.dispose());
    }
    _controllers.clear();
  }
}
