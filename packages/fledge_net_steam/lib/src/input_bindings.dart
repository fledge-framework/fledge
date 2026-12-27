// Hand-written bindings for Steam Input (`ISteamInput`) from
// `sdk/public/steam/steam_api_flat.h` (SDK 1.65). Kept apart from
// `bindings.dart` so a Steamworks library without them only fails the
// program that asks for Steam Input, never networking.
import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// `SteamInputDeviceConnected_t::k_iCallback`: `m_ulConnectedDeviceHandle`
/// (a `uint64`) at 0.
const steamInputDeviceConnectedCallback = 2801;

/// `SteamInputDeviceDisconnected_t::k_iCallback`: `m_ulDisconnectedDeviceHandle`
/// at 0.
const steamInputDeviceDisconnectedCallback = 2802;

/// `SteamInputConfigurationLoaded_t::k_iCallback`: a controller's
/// configuration (re)loaded, so its action origins may have changed.
const steamInputConfigurationLoadedCallback = 2803;

/// `STEAM_INPUT_MAX_COUNT`: the most controllers Steam Input reports.
const steamInputMaxCount = 16;

/// `STEAM_INPUT_MAX_ORIGINS`: the most origins one action can have.
const steamInputMaxOrigins = 8;

/// `InputDigitalActionData_t`: `bState` and `bActive`, one byte each.
final class SteamDigitalActionData extends Struct {
  @Uint8()
  external int state;

  @Uint8()
  external int active;
}

/// `InputAnalogActionData_t`, packed to 1 byte (`#pragma pack(push, 1)` in
/// `isteaminput.h`): `eMode` (an `int32`), `x` and `y` (floats) and
/// `bActive`.
@Packed(1)
final class SteamAnalogActionData extends Struct {
  @Int32()
  external int mode;

  @Float()
  external double x;

  @Float()
  external double y;

  @Uint8()
  external int active;
}

/// What this package asks of `ISteamInput`, one method per flat-API
/// function. [FfiSteamInputApi] is the real one; tests use a fake, so
/// `SteamInput`'s behaviour (call order, caching, callbacks) is tested
/// without Steam. Handles are `uint64` (an `int` here); enums are their
/// integer values.
abstract interface class SteamInputApi {
  /// `Init(bExplicitlyCallRunFrame)`.
  bool init(bool explicitRunFrame);

  /// `Shutdown()`.
  bool shutdown();

  /// `SetInputActionManifestFilePath`.
  bool setManifestPath(String path);

  /// `EnableDeviceCallbacks()`: without it Steam posts no connect or
  /// disconnect callbacks.
  void enableDeviceCallbacks();

  /// `RunFrame()`.
  void runFrame();

  /// `GetConnectedControllers`.
  List<int> connectedControllers();

  /// `GetInputTypeForHandle` (an `ESteamInputType`).
  int inputType(int handle);

  int actionSetHandle(String name);
  void activateActionSet(int handle, int actionSet);
  int digitalActionHandle(String name);
  int analogActionHandle(String name);

  /// `GetDigitalActionData`: (`bState`, `bActive`).
  (bool, bool) digitalData(int handle, int action);

  /// `GetAnalogActionData`: (`eMode`, `x`, `y`, `bActive`).
  (int, double, double, bool) analogData(int handle, int action);

  /// `GetDigitalActionOrigins` / `GetAnalogActionOrigins`
  /// (`EInputActionOrigin`s).
  List<int> digitalOrigins(int handle, int actionSet, int action);
  List<int> analogOrigins(int handle, int actionSet, int action);

  /// `GetActionOriginFromXboxOrigin` (an `EXboxOrigin` in, an origin out).
  int originFromXbox(int handle, int xboxOrigin);

  /// `GetStringForActionOrigin`: its name ("R4", "Left Trackpad Click").
  String originName(int origin);

  /// `GetGlyphPNGForActionOrigin`: the path of a PNG in the Steam install,
  /// or empty. [size] is an `ESteamInputGlyphSize`.
  String glyphPath(int origin, int size);

  /// `TriggerVibration` (speeds 0 to 65535).
  void triggerVibration(int handle, int left, int right);

  /// `ShowBindingPanel`.
  bool showBindingPanel(int handle);
}

/// [SteamInputApi] over the Steamworks library's flat API.
class FfiSteamInputApi implements SteamInputApi {
  FfiSteamInputApi(DynamicLibrary library)
    : _library = library,
      _iface = _interface(library) {
    // Resolve every function now: a library missing one fails here (an
    // ArgumentError, so `Steam.startInput` fails) rather than at some later
    // call in the middle of a frame.
    <Object>[
      _init,
      _shutdown,
      _manifest,
      _enableDevice,
      _runFrame,
      _connected,
      _type,
      _setHandle,
      _activate,
      _digitalHandle,
      _analogHandle,
      _digitalData,
      _analogData,
      _digitalOrigins,
      _analogOrigins,
      _fromXbox,
      _originString,
      _glyph,
      _vibrate,
      _panel,
    ];
    final scratch = calloc<Uint64>(steamInputMaxCount);
    _handles = scratch;
    _origins = calloc<Int32>(steamInputMaxOrigins);
  }

  /// Every flat-API function this binds, by name: what the real-SDK test
  /// checks exists in the library.
  static const symbols = <String>[
    'SteamAPI_ISteamInput_Init',
    'SteamAPI_ISteamInput_Shutdown',
    'SteamAPI_ISteamInput_SetInputActionManifestFilePath',
    'SteamAPI_ISteamInput_EnableDeviceCallbacks',
    'SteamAPI_ISteamInput_RunFrame',
    'SteamAPI_ISteamInput_GetConnectedControllers',
    'SteamAPI_ISteamInput_GetInputTypeForHandle',
    'SteamAPI_ISteamInput_GetActionSetHandle',
    'SteamAPI_ISteamInput_ActivateActionSet',
    'SteamAPI_ISteamInput_GetDigitalActionHandle',
    'SteamAPI_ISteamInput_GetAnalogActionHandle',
    'SteamAPI_ISteamInput_GetDigitalActionData',
    'SteamAPI_ISteamInput_GetAnalogActionData',
    'SteamAPI_ISteamInput_GetDigitalActionOrigins',
    'SteamAPI_ISteamInput_GetAnalogActionOrigins',
    'SteamAPI_ISteamInput_GetActionOriginFromXboxOrigin',
    'SteamAPI_ISteamInput_GetStringForActionOrigin',
    'SteamAPI_ISteamInput_GetGlyphPNGForActionOrigin',
    'SteamAPI_ISteamInput_TriggerVibration',
    'SteamAPI_ISteamInput_ShowBindingPanel',
  ];

  /// The accessors that return the `ISteamInput` interface, newest first:
  /// each SDK exports the one for its interface version (1.65: v007; the
  /// earlier v006 is kept for older SDKs). One of them must exist.
  static const interfaceAccessors = <String>[
    'SteamAPI_SteamInput_v007',
    'SteamAPI_SteamInput_v006',
  ];

  /// The first of [interfaceAccessors] that [provides] says exists, or
  /// throws an [ArgumentError] naming them all.
  static String chooseAccessor(bool Function(String symbol) provides) {
    for (final name in interfaceAccessors) {
      if (provides(name)) return name;
    }
    throw ArgumentError(
      'The Steam library has none of ${interfaceAccessors.join(', ')}: '
      'it lacks Steam Input',
    );
  }

  static Pointer<Void> _interface(DynamicLibrary library) => library
      .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
        chooseAccessor(library.providesSymbol),
      )();

  final DynamicLibrary _library;
  final Pointer<Void> _iface;
  late final Pointer<Uint64> _handles;
  late final Pointer<Int32> _origins;

  late final _init = _library
      .lookupFunction<
        Bool Function(Pointer<Void>, Bool),
        bool Function(Pointer<Void>, bool)
      >('SteamAPI_ISteamInput_Init');
  late final _shutdown = _library
      .lookupFunction<
        Bool Function(Pointer<Void>),
        bool Function(Pointer<Void>)
      >('SteamAPI_ISteamInput_Shutdown');
  late final _manifest = _library
      .lookupFunction<
        Bool Function(Pointer<Void>, Pointer<Utf8>),
        bool Function(Pointer<Void>, Pointer<Utf8>)
      >('SteamAPI_ISteamInput_SetInputActionManifestFilePath');
  late final _enableDevice = _library
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('SteamAPI_ISteamInput_EnableDeviceCallbacks');
  late final _runFrame = _library
      .lookupFunction<
        Void Function(Pointer<Void>, Bool),
        void Function(Pointer<Void>, bool)
      >('SteamAPI_ISteamInput_RunFrame');
  late final _connected = _library
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Uint64>),
        int Function(Pointer<Void>, Pointer<Uint64>)
      >('SteamAPI_ISteamInput_GetConnectedControllers');
  late final _type = _library
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint64),
        int Function(Pointer<Void>, int)
      >('SteamAPI_ISteamInput_GetInputTypeForHandle');
  late final _setHandle = _library
      .lookupFunction<
        Uint64 Function(Pointer<Void>, Pointer<Utf8>),
        int Function(Pointer<Void>, Pointer<Utf8>)
      >('SteamAPI_ISteamInput_GetActionSetHandle');
  late final _activate = _library
      .lookupFunction<
        Void Function(Pointer<Void>, Uint64, Uint64),
        void Function(Pointer<Void>, int, int)
      >('SteamAPI_ISteamInput_ActivateActionSet');
  late final _digitalHandle = _library
      .lookupFunction<
        Uint64 Function(Pointer<Void>, Pointer<Utf8>),
        int Function(Pointer<Void>, Pointer<Utf8>)
      >('SteamAPI_ISteamInput_GetDigitalActionHandle');
  late final _analogHandle = _library
      .lookupFunction<
        Uint64 Function(Pointer<Void>, Pointer<Utf8>),
        int Function(Pointer<Void>, Pointer<Utf8>)
      >('SteamAPI_ISteamInput_GetAnalogActionHandle');
  late final _digitalData = _library
      .lookupFunction<
        SteamDigitalActionData Function(Pointer<Void>, Uint64, Uint64),
        SteamDigitalActionData Function(Pointer<Void>, int, int)
      >('SteamAPI_ISteamInput_GetDigitalActionData');
  late final _analogData = _library
      .lookupFunction<
        SteamAnalogActionData Function(Pointer<Void>, Uint64, Uint64),
        SteamAnalogActionData Function(Pointer<Void>, int, int)
      >('SteamAPI_ISteamInput_GetAnalogActionData');
  late final _digitalOrigins = _library
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint64, Uint64, Uint64, Pointer<Int32>),
        int Function(Pointer<Void>, int, int, int, Pointer<Int32>)
      >('SteamAPI_ISteamInput_GetDigitalActionOrigins');
  late final _analogOrigins = _library
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint64, Uint64, Uint64, Pointer<Int32>),
        int Function(Pointer<Void>, int, int, int, Pointer<Int32>)
      >('SteamAPI_ISteamInput_GetAnalogActionOrigins');
  late final _fromXbox = _library
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint64, Int32),
        int Function(Pointer<Void>, int, int)
      >('SteamAPI_ISteamInput_GetActionOriginFromXboxOrigin');
  late final _originString = _library
      .lookupFunction<
        Pointer<Utf8> Function(Pointer<Void>, Int32),
        Pointer<Utf8> Function(Pointer<Void>, int)
      >('SteamAPI_ISteamInput_GetStringForActionOrigin');
  late final _glyph = _library
      .lookupFunction<
        Pointer<Utf8> Function(Pointer<Void>, Int32, Int32, Uint32),
        Pointer<Utf8> Function(Pointer<Void>, int, int, int)
      >('SteamAPI_ISteamInput_GetGlyphPNGForActionOrigin');
  late final _vibrate = _library
      .lookupFunction<
        Void Function(Pointer<Void>, Uint64, Uint16, Uint16),
        void Function(Pointer<Void>, int, int, int)
      >('SteamAPI_ISteamInput_TriggerVibration');
  late final _panel = _library
      .lookupFunction<
        Bool Function(Pointer<Void>, Uint64),
        bool Function(Pointer<Void>, int)
      >('SteamAPI_ISteamInput_ShowBindingPanel');

  T _withName<T>(String name, T Function(Pointer<Utf8>) use) {
    final text = name.toNativeUtf8();
    try {
      return use(text);
    } finally {
      calloc.free(text);
    }
  }

  @override
  bool init(bool explicitRunFrame) => _init(_iface, explicitRunFrame);

  @override
  bool shutdown() => _shutdown(_iface);

  @override
  bool setManifestPath(String path) =>
      _withName(path, (p) => _manifest(_iface, p));

  @override
  void enableDeviceCallbacks() => _enableDevice(_iface);

  @override
  // `RunFrame(bool bReservedValue)`: the parameter is reserved and Steam's
  // own default is true; passing false could skip Steam's frame update.
  void runFrame() => _runFrame(_iface, true);

  @override
  List<int> connectedControllers() {
    final count = _connected(_iface, _handles).clamp(0, steamInputMaxCount);
    return [for (var i = 0; i < count; i++) _handles[i]];
  }

  @override
  int inputType(int handle) => _type(_iface, handle);

  @override
  int actionSetHandle(String name) =>
      _withName(name, (p) => _setHandle(_iface, p));

  @override
  void activateActionSet(int handle, int actionSet) =>
      _activate(_iface, handle, actionSet);

  @override
  int digitalActionHandle(String name) =>
      _withName(name, (p) => _digitalHandle(_iface, p));

  @override
  int analogActionHandle(String name) =>
      _withName(name, (p) => _analogHandle(_iface, p));

  @override
  (bool, bool) digitalData(int handle, int action) {
    final data = _digitalData(_iface, handle, action);
    return (data.state != 0, data.active != 0);
  }

  @override
  (int, double, double, bool) analogData(int handle, int action) {
    final data = _analogData(_iface, handle, action);
    return (data.mode, data.x, data.y, data.active != 0);
  }

  List<int> _readOrigins(int count) => [
    for (var i = 0; i < count.clamp(0, steamInputMaxOrigins); i++) _origins[i],
  ];

  @override
  List<int> digitalOrigins(int handle, int actionSet, int action) =>
      _readOrigins(
        _digitalOrigins(_iface, handle, actionSet, action, _origins),
      );

  @override
  List<int> analogOrigins(int handle, int actionSet, int action) =>
      _readOrigins(_analogOrigins(_iface, handle, actionSet, action, _origins));

  @override
  int originFromXbox(int handle, int xboxOrigin) =>
      _fromXbox(_iface, handle, xboxOrigin);

  String _text(Pointer<Utf8> text) =>
      text == nullptr ? '' : text.toDartString();

  @override
  String originName(int origin) => _text(_originString(_iface, origin));

  @override
  String glyphPath(int origin, int size) =>
      _text(_glyph(_iface, origin, size, 0));

  @override
  void triggerVibration(int handle, int left, int right) =>
      _vibrate(_iface, handle, left.clamp(0, 65535), right.clamp(0, 65535));

  @override
  bool showBindingPanel(int handle) => _panel(_iface, handle);
}
