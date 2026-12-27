import 'package:fledge_net_steam/fledge_net_steam.dart';
import 'package:fledge_net_steam/src/input_bindings.dart';
import 'package:test/test.dart';

import 'fake_steam_input_api.dart';

void main() {
  late FakeSteamInputApi api;
  late SteamInput input;

  setUp(() {
    api = FakeSteamInputApi();
    input = SteamInput(api);
  });

  group('start and stop', () {
    test(
      'starts in explicit-RunFrame mode, then turns device callbacks on',
      () {
        input.start();
        expect(api.calls, ['init(true)', 'enableDeviceCallbacks']);
        expect(input.isRunning, isTrue);
      },
    );

    test('a manifest path is set after the callbacks are on', () {
      input.start(manifestPath: '/game/game_actions_1.vdf');
      expect(api.calls, [
        'init(true)',
        'enableDeviceCallbacks',
        'manifest(/game/game_actions_1.vdf)',
      ]);
    });

    test('a refused manifest path throws and gives Steam Input back', () {
      api.manifestResult = false;
      expect(
        () => input.start(manifestPath: '/game/game_actions_1.vdf'),
        throwsA(isA<SteamInputException>()),
      );
      expect(input.isRunning, isFalse);
      expect(api.calls, [
        'init(true)',
        'enableDeviceCallbacks',
        'manifest(/game/game_actions_1.vdf)',
        'shutdown',
      ]);
      final count = api.calls.length;
      input.runFrame();
      expect(api.calls, hasLength(count));
    });

    test('starting twice does nothing more', () {
      input
        ..start()
        ..start();
      expect(api.calls.where((c) => c == 'init(true)'), hasLength(1));
    });

    test('a refused Init throws and leaves it stopped', () {
      api.initResult = false;
      expect(input.start, throwsA(isA<SteamInputException>()));
      expect(input.isRunning, isFalse);
      expect(api.calls, ['init(true)']);
      input.runFrame();
      expect(api.calls, ['init(true)']);
    });

    test('after stop every call is a safe no-op', () async {
      api
        ..controllers = [1]
        ..digitalActions['use'] = 5
        ..sets['colony'] = 2;
      input.start();
      input.stop();
      expect(api.calls.last, 'shutdown');
      final count = api.calls.length;
      input
        ..runFrame()
        ..activate(1, 2)
        ..vibrate(1, low: 1);
      expect(input.controllers, isEmpty);
      expect(input.digital('use'), 0);
      expect(input.actionSet('colony'), 0);
      expect(input.digitalData(1, 5).pressed, isFalse);
      expect(input.analogData(1, 5).active, isFalse);
      expect(input.digitalOrigins(1, 2, 5), isEmpty);
      expect(input.originName(3), '');
      expect(input.glyphPath(3, SteamGlyphSize.small), isNull);
      expect(input.openBindingPanel(1), isFalse);
      expect(input.inputType(1), SteamInputType.unknown);
      input.handleCallback(steamInputDeviceConnectedCallback, 9);
      expect(api.calls.length, count);
      input.stop(); // twice is fine
      expect(api.calls.where((c) => c == 'shutdown'), hasLength(1));
    });

    test('nothing works before start', () {
      api.controllers = [1];
      expect(input.controllers, isEmpty);
      input.runFrame();
      expect(api.calls, isEmpty);
    });
  });

  group('frames and data', () {
    setUp(() => input.start());

    test('runFrame reaches Steam, before the data it was called for', () {
      api.digital[(7, 5)] = (true, true);
      input
        ..runFrame()
        ..digitalData(7, 5);
      expect(api.calls.sublist(2), ['runFrame', 'digitalData']);
    });

    test('digital data: pressed only while active', () {
      api.digital[(7, 5)] = (true, true);
      expect(input.digitalData(7, 5).pressed, isTrue);
      // Overlay or another window has the pad: inactive reads as released.
      api.digital[(7, 5)] = (true, false);
      final data = input.digitalData(7, 5);
      expect(data.pressed, isFalse);
      expect(data.active, isFalse);
    });

    test('analog data passes Steam\'s values through; inactive is zero', () {
      api.analog[(7, 6)] = (1, 0.5, -0.25, true);
      final data = input.analogData(7, 6);
      expect((data.x, data.y, data.active), (0.5, -0.25, true));
      api.analog[(7, 6)] = (1, 0.5, -0.25, false);
      final off = input.analogData(7, 6);
      expect((off.x, off.y, off.active), (0, 0, false));
    });

    test('a zero action handle reads as nothing', () {
      expect(input.digitalData(7, 0).active, isFalse);
      expect(input.analogData(7, 0).active, isFalse);
      expect(input.digitalOrigins(7, 1, 0), isEmpty);
    });

    test('handles are asked for once; a zero is asked for again', () {
      api.digitalActions['use'] = 5;
      expect(input.digital('use'), 5);
      expect(input.digital('use'), 5);
      expect(api.lookups, 1);
      expect(input.digital('missing'), 0);
      expect(input.digital('missing'), 0);
      expect(api.lookups, 3);
      api.digitalActions['missing'] = 8;
      expect(input.digital('missing'), 8);
    });

    test('connected controllers, type, action sets', () {
      api
        ..controllers = [111, 222]
        ..types[111] = 13
        ..types[222] = 99
        ..sets['colony'] = 3;
      expect(input.controllers, [111, 222]);
      expect(input.inputType(111), SteamInputType.ps5);
      expect(input.inputType(222), SteamInputType.unknown);
      expect(input.actionSet('colony'), 3);
      input.activate(111, 3);
      expect(api.calls.last, 'activate(111, 3)');
    });

    test('origins, names, glyph paths and the Xbox origin', () {
      api
        ..origins[(1, 2, 3)] = [40, 41]
        ..names[40] = 'R4'
        ..glyphs[40] = '/steam/glyphs/r4.png'
        ..xboxOrigins[(1, 0)] = 49;
      expect(input.digitalOrigins(1, 2, 3), [40, 41]);
      expect(input.analogOrigins(1, 2, 3), [40, 41]);
      expect(input.originName(40), 'R4');
      expect(
        input.glyphPath(40, SteamGlyphSize.medium),
        '/steam/glyphs/r4.png',
      );
      expect(input.glyphPath(41, SteamGlyphSize.medium), isNull);
      expect(input.originFromXbox(1, 0), 49);
    });

    test('vibration: motor strengths 0 to 1 become 0 to 65535', () {
      input
        ..vibrate(4, low: 1, high: 0.5)
        ..vibrate(4)
        ..vibrate(4, low: 5, high: -1);
      expect(api.calls.sublist(2), [
        'vibrate(4, 65535, 32768)',
        'vibrate(4, 0, 0)',
        'vibrate(4, 65535, 0)',
      ]);
    });

    test('the binding panel opens', () {
      expect(input.openBindingPanel(4), isTrue);
      expect(api.calls.last, 'panel(4)');
    });
  });

  group('device callbacks', () {
    setUp(() => input.start());

    test('connect, disconnect and configuration reach their streams', () async {
      final connections = <SteamControllerConnection>[];
      var loaded = 0;
      input.connections.listen(connections.add);
      input.configurationChanged.listen((_) => loaded++);
      input
        ..handleCallback(steamInputDeviceConnectedCallback, 123456789012345)
        ..handleCallback(steamInputDeviceDisconnectedCallback, 123456789012345)
        ..handleCallback(steamInputConfigurationLoadedCallback, 5)
        ..handleCallback(9999, 1); // not ours
      await Future<void>.delayed(Duration.zero);
      expect(connections.map((c) => (c.handle, c.connected)), [
        (123456789012345, true),
        (123456789012345, false),
      ]);
      expect(loaded, 1);
    });
  });

  group('SteamInputType', () {
    test('maps Steam\'s numbers', () {
      expect(SteamInputType.of(0), SteamInputType.unknown);
      expect(SteamInputType.of(2), SteamInputType.xbox360);
      expect(SteamInputType.of(5), SteamInputType.ps4);
      expect(SteamInputType.of(10), SteamInputType.switchPro);
      expect(SteamInputType.of(13), SteamInputType.ps5);
      expect(SteamInputType.of(14), SteamInputType.steamDeck);
      expect(SteamInputType.of(-1), SteamInputType.unknown);
      expect(SteamInputType.of(500), SteamInputType.unknown);
    });
  });
}
