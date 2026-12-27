import 'package:fledge_net_steam/fledge_net_steam.dart';

/// A pretend `ISteamInput`: records every call, in order, and answers from
/// fields a test sets.
class FakeSteamInputApi implements SteamInputApi {
  /// Every call, in order ("init(true)", "enableDeviceCallbacks", …).
  final List<String> calls = [];

  bool initResult = true;
  List<int> controllers = [];
  final Map<int, int> types = {};
  final Map<String, int> sets = {};
  final Map<String, int> digitalActions = {};
  final Map<String, int> analogActions = {};
  final Map<(int, int), (bool, bool)> digital = {};
  final Map<(int, int), (int, double, double, bool)> analog = {};
  final Map<(int, int, int), List<int>> origins = {};
  final Map<(int, int), int> xboxOrigins = {};
  final Map<int, String> names = {};
  final Map<int, String> glyphs = {};
  int lookups = 0;

  /// What `setManifestPath` answers.
  bool manifestResult = true;

  @override
  bool init(bool explicitRunFrame) {
    calls.add('init($explicitRunFrame)');
    return initResult;
  }

  @override
  bool shutdown() {
    calls.add('shutdown');
    return true;
  }

  @override
  bool setManifestPath(String path) {
    calls.add('manifest($path)');
    return manifestResult;
  }

  @override
  void enableDeviceCallbacks() => calls.add('enableDeviceCallbacks');

  @override
  void runFrame() => calls.add('runFrame');

  @override
  List<int> connectedControllers() => [...controllers];

  @override
  int inputType(int handle) => types[handle] ?? 0;

  @override
  int actionSetHandle(String name) {
    lookups++;
    return sets[name] ?? 0;
  }

  @override
  void activateActionSet(int handle, int actionSet) =>
      calls.add('activate($handle, $actionSet)');

  @override
  int digitalActionHandle(String name) {
    lookups++;
    return digitalActions[name] ?? 0;
  }

  @override
  int analogActionHandle(String name) {
    lookups++;
    return analogActions[name] ?? 0;
  }

  @override
  (bool, bool) digitalData(int handle, int action) {
    calls.add('digitalData');
    return digital[(handle, action)] ?? (false, true);
  }

  @override
  (int, double, double, bool) analogData(int handle, int action) {
    calls.add('analogData');
    return analog[(handle, action)] ?? (0, 0, 0, true);
  }

  @override
  List<int> digitalOrigins(int handle, int actionSet, int action) =>
      origins[(handle, actionSet, action)] ?? const [];

  @override
  List<int> analogOrigins(int handle, int actionSet, int action) =>
      origins[(handle, actionSet, action)] ?? const [];

  @override
  int originFromXbox(int handle, int xboxOrigin) =>
      xboxOrigins[(handle, xboxOrigin)] ?? 0;

  @override
  String originName(int origin) => names[origin] ?? '';

  @override
  String glyphPath(int origin, int size) => glyphs[origin] ?? '';

  @override
  void triggerVibration(int handle, int left, int right) =>
      calls.add('vibrate($handle, $left, $right)');

  @override
  bool showBindingPanel(int handle) {
    calls.add('panel($handle)');
    return true;
  }
}
