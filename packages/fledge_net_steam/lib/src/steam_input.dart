import 'dart:async';

import 'input_bindings.dart';

/// What kind of controller Steam says is behind a handle
/// (`ESteamInputType`).
enum SteamInputType {
  unknown,
  steamController,
  xbox360,
  xboxOne,
  generic,
  ps4,
  appleMfi,
  android,
  switchJoyConPair,
  switchJoyConSingle,
  switchPro,
  mobileTouch,
  ps3,
  ps5,
  steamDeck;

  /// The type for Steam's integer, [unknown] for one this doesn't know.
  static SteamInputType of(int value) =>
      value >= 0 && value < values.length ? values[value] : unknown;
}

/// How big a glyph picture Steam finds (`ESteamInputGlyphSize`).
enum SteamGlyphSize { small, medium, large }

/// A controller connecting to or leaving Steam Input.
class SteamControllerConnection {
  const SteamControllerConnection(this.handle, {required this.connected});

  /// Steam's handle for the controller (an `InputHandle_t`, 64 bits).
  final int handle;
  final bool connected;

  @override
  String toString() =>
      'SteamControllerConnection($handle, '
      '${connected ? 'connected' : 'disconnected'})';
}

/// A digital action (a button) as of the last frame.
class SteamDigitalData {
  const SteamDigitalData({required this.pressed, required this.active});

  static const none = SteamDigitalData(pressed: false, active: false);

  /// Held now.
  final bool pressed;

  /// Whether the action exists in the active action set for the pad (false
  /// when another set is active, or the overlay or another window has the
  /// pad): an inactive action reads as released.
  final bool active;
}

/// An analog action (a stick, a trigger) as of the last frame, as Steam
/// reports it: +y is **up**.
class SteamAnalogData {
  const SteamAnalogData({
    required this.x,
    required this.y,
    required this.active,
  });

  static const none = SteamAnalogData(x: 0, y: 0, active: false);

  final double x;
  final double y;
  final bool active;
}

/// Steam Input couldn't start.
class SteamInputException implements Exception {
  const SteamInputException(this.message);

  final String message;

  @override
  String toString() => 'SteamInputException: $message';
}

/// What a game needs from Steam Input. [SteamInput] is the real one; tests
/// use a fake, so code built on it runs without Steam.
///
/// Call [runFrame] once a frame, before reading: Steam Input doesn't update
/// itself under manual callback dispatch.
abstract interface class SteamControllers {
  /// Controllers connecting and leaving, from Steam's device callbacks.
  Stream<SteamControllerConnection> get connections;

  /// A controller's configuration loaded or changed: its action origins may
  /// have changed.
  Stream<void> get configurationChanged;

  /// Updates Steam Input's state. Call before reading each frame.
  void runFrame();

  /// The controllers connected now (at most 16).
  List<int> get controllers;

  /// The kind of controller behind [handle].
  SteamInputType inputType(int handle);

  /// The handle of action set [name] (0 if the game's action manifest has no
  /// such set).
  int actionSet(String name);

  /// The handle of digital action [name] or analog action [name]. Action
  /// names are unique across the whole manifest: handles are looked up by
  /// name alone, with no action set.
  int digital(String name);
  int analog(String name);

  /// Makes [actionSet] the one [handle] reads.
  void activate(int handle, int actionSet);

  SteamDigitalData digitalData(int handle, int action);
  SteamAnalogData analogData(int handle, int action);

  /// The physical inputs [action] is on for [handle] in [actionSet]
  /// (`EInputActionOrigin`s), as the player has bound it.
  List<int> digitalOrigins(int handle, int actionSet, int action);
  List<int> analogOrigins(int handle, int actionSet, int action);

  /// The origin of Xbox button [xboxOrigin] (an `EXboxOrigin`) on [handle],
  /// to compare with an action's origins to see which Xbox button it is.
  int originFromXbox(int handle, int xboxOrigin);

  /// What Steam calls [origin] ("Left Trackpad Click", "R4").
  String originName(int origin);

  /// The path of Steam's picture of [origin], or null if it has none.
  String? glyphPath(int origin, SteamGlyphSize size);

  /// Vibrates [handle], motors 0 to 1 (Steam has no duration: stop it with
  /// zeros).
  void vibrate(int handle, {double low = 0, double high = 0});

  /// Opens Steam's binding screen for [handle], where the player remaps.
  bool openBindingPanel(int handle);
}

/// Steam Input, over the Steamworks flat API: `Steam.startInput` makes it.
///
/// Started in explicit-`RunFrame` mode, since manual callback dispatch never
/// runs Steam's own per-frame update. Its device callbacks come through
/// `Steam.pump` ([handleCallback]).
class SteamInput implements SteamControllers {
  SteamInput(this._api);

  final SteamInputApi _api;
  final _connections = StreamController<SteamControllerConnection>.broadcast();
  final _configuration = StreamController<void>.broadcast();
  final Map<String, int> _sets = {};
  final Map<String, int> _digital = {};
  final Map<String, int> _analog = {};
  bool _started = false;
  bool _stopped = false;

  bool get _live => _started && !_stopped;

  /// Whether [start] has succeeded and [stop] hasn't been called.
  bool get isRunning => _live;

  /// Starts Steam Input: `Init` (explicit `RunFrame`), then
  /// `EnableDeviceCallbacks` (Steam posts no connect or disconnect callbacks
  /// until asked), then, if given, the action manifest's absolute path (for
  /// a game that ships its own `game_actions_<appid>.vdf`).
  ///
  /// Throws [SteamInputException] if Steam Input won't start or refuses the
  /// manifest (it is shut down again, and nothing is left running).
  void start({String? manifestPath}) {
    if (_started || _stopped) return;
    if (!_api.init(true)) {
      throw const SteamInputException('Steam Input did not start');
    }
    _api.enableDeviceCallbacks();
    if (manifestPath != null && !_api.setManifestPath(manifestPath)) {
      // Running without the game's actions would be a source with nothing
      // to read; give Steam Input back and let the caller fall back.
      _api.shutdown();
      throw SteamInputException(
        'Steam Input refused the action manifest at $manifestPath',
      );
    }
    _started = true;
  }

  /// Stops Steam Input. Everything afterwards is a no-op or empty.
  void stop() {
    if (!_live) return;
    _stopped = true;
    _api.shutdown();
    unawaited(_connections.close());
    unawaited(_configuration.close());
  }

  /// A Steam callback, from `Steam.pump`: [id] is its callback number and
  /// [handle] the first 64 bits of its data (the device handle).
  void handleCallback(int id, int handle) {
    if (!_live) return;
    switch (id) {
      case steamInputDeviceConnectedCallback:
        _connections.add(SteamControllerConnection(handle, connected: true));
      case steamInputDeviceDisconnectedCallback:
        _connections.add(SteamControllerConnection(handle, connected: false));
      case steamInputConfigurationLoadedCallback:
        _configuration.add(null);
    }
  }

  @override
  Stream<SteamControllerConnection> get connections => _connections.stream;

  @override
  Stream<void> get configurationChanged => _configuration.stream;

  @override
  void runFrame() {
    if (_live) _api.runFrame();
  }

  @override
  List<int> get controllers => _live ? _api.connectedControllers() : const [];

  @override
  SteamInputType inputType(int handle) => _live
      ? SteamInputType.of(_api.inputType(handle))
      : SteamInputType.unknown;

  // A zero handle means Steam doesn't know the name (yet: the manifest may
  // still be loading), so it isn't remembered.
  int _handle(Map<String, int> cache, String name, int Function(String) ask) {
    if (!_live) return 0;
    final known = cache[name];
    if (known != null) return known;
    final handle = ask(name);
    if (handle != 0) cache[name] = handle;
    return handle;
  }

  @override
  int actionSet(String name) => _handle(_sets, name, _api.actionSetHandle);

  @override
  int digital(String name) => _handle(_digital, name, _api.digitalActionHandle);

  @override
  int analog(String name) => _handle(_analog, name, _api.analogActionHandle);

  @override
  void activate(int handle, int actionSet) {
    if (_live) _api.activateActionSet(handle, actionSet);
  }

  @override
  SteamDigitalData digitalData(int handle, int action) {
    if (!_live || action == 0) return SteamDigitalData.none;
    final (pressed, active) = _api.digitalData(handle, action);
    return SteamDigitalData(pressed: pressed && active, active: active);
  }

  @override
  SteamAnalogData analogData(int handle, int action) {
    if (!_live || action == 0) return SteamAnalogData.none;
    final (_, x, y, active) = _api.analogData(handle, action);
    return active
        ? SteamAnalogData(x: x, y: y, active: true)
        : SteamAnalogData.none;
  }

  @override
  List<int> digitalOrigins(int handle, int actionSet, int action) =>
      _live && action != 0
      ? _api.digitalOrigins(handle, actionSet, action)
      : const [];

  @override
  List<int> analogOrigins(int handle, int actionSet, int action) =>
      _live && action != 0
      ? _api.analogOrigins(handle, actionSet, action)
      : const [];

  @override
  int originFromXbox(int handle, int xboxOrigin) =>
      _live ? _api.originFromXbox(handle, xboxOrigin) : 0;

  @override
  String originName(int origin) => _live ? _api.originName(origin) : '';

  @override
  String? glyphPath(int origin, SteamGlyphSize size) {
    if (!_live) return null;
    final path = _api.glyphPath(origin, size.index);
    return path.isEmpty ? null : path;
  }

  @override
  void vibrate(int handle, {double low = 0, double high = 0}) {
    if (!_live) return;
    _api.triggerVibration(
      handle,
      (low.clamp(0.0, 1.0) * 65535).round(),
      (high.clamp(0.0, 1.0) * 65535).round(),
    );
  }

  @override
  bool openBindingPanel(int handle) => _live && _api.showBindingPanel(handle);
}
