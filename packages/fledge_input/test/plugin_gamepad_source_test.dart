import 'package:fledge_input/fledge_input.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// On Windows the gamepads plugin builds its rumble backend (a blocking
// GameInput enumeration) at the first rumble-family call, on the platform
// thread. Listing the pads must bring it up, once, so that cost lands while
// a game loads rather than at its first vibration.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('xyz.luan/gamepads');
  late List<String> calls;
  late List<Map<String, Object?>> pads;

  setUp(() {
    calls = [];
    pads = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return switch (call.method) {
            'listGamepads' => pads,
            'hasRumble' => true,
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('the first listing of a pad brings rumble up, once', () async {
    pads = [
      {'id': 'pad-1', 'name': 'Pad'},
    ];
    final source = PluginGamepadSource();
    expect((await source.list()).single.id, 'pad-1');
    await Future<void>.delayed(Duration.zero);
    expect(calls.where((c) => c == 'hasRumble'), hasLength(1));
    expect(await source.rumbleWarmUp, isNotNull);

    await source.list();
    await Future<void>.delayed(Duration.zero);
    expect(calls.where((c) => c == 'hasRumble'), hasLength(1));
    source.dispose();
  });

  test('with no pad there is nothing to warm', () async {
    final source = PluginGamepadSource();
    expect(await source.list(), isEmpty);
    expect(await source.rumbleWarmUp, isNull);
    await Future<void>.delayed(Duration.zero);
    expect(calls, ['listGamepads']);

    // A pad plugged in later warms it then.
    pads = [
      {'id': 'pad-1', 'name': 'Pad'},
    ];
    await source.list();
    await Future<void>.delayed(Duration.zero);
    expect(calls.where((c) => c == 'hasRumble'), hasLength(1));
    source.dispose();
  });
}
