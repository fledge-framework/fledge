import 'dart:ffi';
import 'dart:io';

import 'package:fledge_net_steam/src/bindings.dart';
import 'package:fledge_net_steam/src/input_bindings.dart';
import 'package:test/test.dart';

/// Checks every function this package binds exists in the real Steamworks
/// library, without initialising Steam. Runs when `STEAMWORKS_SDK` points
/// at an extracted Steamworks SDK (the folder holding `sdk/`); skipped
/// otherwise (CI has no SDK).
void main() {
  inputBindingsSourceChecks();
  final sdk = Platform.environment['STEAMWORKS_SDK'];
  final library = sdk == null ? null : _libraryIn(sdk);

  test(
    'every bound Steamworks function exists in the SDK library',
    () {
      final bindings = SteamBindings(DynamicLibrary.open(library!));
      expect(bindings.initFlat, isNotNull);
      expect(bindings.messagesSend, isNotNull);
    },
    skip: library == null
        ? 'Set STEAMWORKS_SDK to an extracted Steamworks SDK to run'
        : null,
  );

  test(
    'every bound Steam Input function exists in the SDK library',
    () {
      final lib = DynamicLibrary.open(library!);
      for (final name in FfiSteamInputApi.symbols) {
        expect(lib.providesSymbol(name), isTrue, reason: name);
      }
      // The accessor this SDK has (v007 in 1.65; v006 in older ones).
      final accessor = FfiSteamInputApi.chooseAccessor(lib.providesSymbol);
      expect(FfiSteamInputApi.interfaceAccessors, contains(accessor));
      // Device callbacks are off by default: the one that turns them on.
      expect(
        FfiSteamInputApi.symbols,
        contains('SteamAPI_ISteamInput_EnableDeviceCallbacks'),
      );
      // Constructing it looks every function up.
      expect(() => FfiSteamInputApi(lib), returnsNormally);
    },
    skip: library == null
        ? 'Set STEAMWORKS_SDK to an extracted Steamworks SDK to run'
        : null,
  );

  test('the Steam Input structs have the sizes the header gives', () {
    // InputDigitalActionData_t: two bools. InputAnalogActionData_t is
    // packed to 1 byte: an int32, two floats and a bool.
    expect(sizeOf<SteamDigitalActionData>(), 2);
    expect(sizeOf<SteamAnalogActionData>(), 13);
  });
}

String? _libraryIn(String sdk) {
  final bin = '$sdk/sdk/redistributable_bin';
  final path = switch (Platform.operatingSystem) {
    'windows' => '$bin/win64/steam_api64.dll',
    'macos' => '$bin/osx/libsteam_api.dylib',
    _ => '$bin/linux64/libsteam_api.so',
  };
  return File(path).existsSync() ? path : null;
}

/// The FFI bindings' own consistency, without a Steam library: what the
/// real-SDK test above can't catch here.
void inputBindingsSourceChecks() {
  group('FfiSteamInputApi source', () {
    final source = File('lib/src/input_bindings.dart').readAsStringSync();

    test('every symbol it looks up is in `symbols`', () {
      final used = RegExp(
        r"'(SteamAPI_[A-Za-z_0-9]+)'",
      ).allMatches(source).map((m) => m.group(1)!).toSet();
      expect({
        ...FfiSteamInputApi.symbols,
        ...FfiSteamInputApi.interfaceAccessors,
      }, used);
    });

    test('the accessors are newest first, and v007 is one of them', () {
      expect(FfiSteamInputApi.interfaceAccessors, [
        'SteamAPI_SteamInput_v007',
        'SteamAPI_SteamInput_v006',
      ]);
    });

    test('an SDK with v007 uses it, even when v006 is there too', () {
      expect(
        FfiSteamInputApi.chooseAccessor((_) => true),
        'SteamAPI_SteamInput_v007',
      );
      expect(
        FfiSteamInputApi.chooseAccessor((n) => n == 'SteamAPI_SteamInput_v007'),
        'SteamAPI_SteamInput_v007',
      );
    });

    test('an older SDK with only v006 falls back to it', () {
      expect(
        FfiSteamInputApi.chooseAccessor((n) => n == 'SteamAPI_SteamInput_v006'),
        'SteamAPI_SteamInput_v006',
      );
    });

    test('a library with neither accessor is refused, naming both', () {
      expect(
        () => FfiSteamInputApi.chooseAccessor((_) => false),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            allOf(contains('v007'), contains('v006')),
          ),
        ),
      );
    });

    test('the constructor resolves every function it binds', () {
      final lazy = RegExp(r'late final _\w+ = _library').allMatches(source);
      final start = source.indexOf('<Object>[');
      final eager = source
          .substring(start, source.indexOf('];', start))
          .split(',')
          .where((e) => e.trim().replaceAll('<Object>[', '').trim().isNotEmpty);
      expect(eager.length, lazy.length);
    });

    test('RunFrame gets its reserved value as true', () {
      expect(source, contains('_runFrame(_iface, true)'));
      expect(source, isNot(contains('_runFrame(_iface, false)')));
    });

    test('a library without Steam Input fails construction', () {
      expect(
        () => FfiSteamInputApi(DynamicLibrary.process()),
        throwsArgumentError,
      );
    });
  });
}
