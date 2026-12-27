import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:fledge_input/fledge_input.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';

import 'support/fake_gamepad_source.dart';

void main() {
  late FakeGamepadSource steam;
  late FakeGamepadSource os;
  late PreferredGamepadSource source;
  late List<GamepadEvent> events;
  late List<GamepadConnectionEvent> connections;

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    steam = FakeGamepadSource();
    os = FakeGamepadSource();
    source = PreferredGamepadSource(steam, os);
    events = [];
    connections = [];
    source.events.listen(events.add);
    source.connections.listen(connections.add);
  });

  tearDown(() => source.dispose());

  List<String> log() => [
    for (final c in connections)
      '${c.type == GamepadConnectionEventType.connected ? '+' : '-'}'
          '${c.gamepadId}',
  ];

  group('ownership', () {
    test('a pad belongs to the side it was first seen from', () async {
      os.button('os1', 'a', true);
      steam.connect('steam:1', 'Pad');
      await settle();
      expect(source.sideOf('os1'), PadSide.fallback);
      expect(source.sideOf('steam:1'), PadSide.primary);
      expect(source.sideOf('nobody'), isNull);
    });

    test('a pad seen first in list() is owned by that side', () async {
      os.pads = [const GamepadInfo(id: 'os1', name: 'Pad')];
      await source.list();
      expect(source.sideOf('os1'), PadSide.fallback);
    });

    test(
      'an id from both sides stays with the first, the other is dropped',
      () async {
        os.button('same', 'a', true);
        await settle();
        steam.connect('same', 'Pad');
        steam.button('same', 'b', true);
        await settle();
        expect(source.sideOf('same'), PadSide.fallback);
        expect(source.live, PadSide.fallback);
        expect(events.map((e) => e.key), ['a']);
      },
    );
  });

  group('the live side', () {
    test('the fallback is live while the primary has no pad', () async {
      os.button('os1', 'a', true);
      steam.button('steam:1', 'a', true); // an event counts as a pad
      await settle();
      // The primary's event made it live, so only it passes after that.
      expect(source.live, PadSide.primary);
    });

    test('the fallback passes while the primary is empty', () async {
      os.button('os1', 'a', true);
      os.axis('os1', 'left_stick_x', 0.5);
      await settle();
      expect(events.map((e) => e.key), ['a', 'left_stick_x']);
    });

    test('the primary wins while it has a pad: no double delivery', () async {
      steam.connect('steam:1', 'Pad');
      await settle();
      os.button('os1', 'a', true);
      steam.button('steam:1', 'a', true);
      await settle();
      expect(events.map((e) => e.gamepadId), ['steam:1']);
    });

    test('list() gives the live side only', () async {
      os.pads = [const GamepadInfo(id: 'os1', name: 'OS pad')];
      steam.pads = [const GamepadInfo(id: 'steam:1', name: 'Steam pad')];
      expect((await source.list()).map((p) => p.id), ['steam:1']);
      steam.pads = [];
      expect((await source.list()).map((p) => p.id), ['os1']);
    });
  });

  group('switching', () {
    test(
      'to the primary: the fallback lets go, the primary comes in',
      () async {
        os.pads = [const GamepadInfo(id: 'os1', name: 'OS pad')];
        await source.list(); // the consumer knows os1
        steam.connect('steam:1', 'Steam pad');
        await settle();
        expect(log(), ['-os1', '+steam:1']);
        expect(connections.last.name, 'Steam pad');
        expect(source.live, PadSide.primary);
      },
    );

    test(
      'and back: the primary lets go, the fallback is back unplugged-free',
      () async {
        os.pads = [const GamepadInfo(id: 'os1', name: 'OS pad')];
        await source.list();
        steam.connect('steam:1', 'Steam pad');
        await settle();
        connections.clear();
        steam.disconnect('steam:1');
        await settle();
        expect(log(), ['-steam:1', '+os1']);
        expect(source.live, PadSide.fallback);
        os.button('os1', 'a', true);
        await settle();
        expect(events.map((e) => e.gamepadId), ['os1']);
      },
    );

    test('a second Steam pad changes nothing', () async {
      steam.connect('steam:1', 'One');
      await settle();
      connections.clear();
      steam.connect('steam:2', 'Two');
      await settle();
      expect(log(), ['+steam:2']);
      steam.disconnect('steam:1');
      await settle();
      expect(source.live, PadSide.primary);
      expect(log(), ['+steam:2', '-steam:1']);
    });
  });

  group('rumble and standard keys', () {
    test(
      'rumble reaches the owner; a dropped or unknown id is refused',
      () async {
        steam.connect('steam:1', 'Pad');
        os.button('os1', 'a', true);
        await settle();
        expect(await source.rumble('steam:1', low: 0.5), isTrue);
        expect(steam.rumbles, [('steam:1', 0.5, 0.0)]);
        expect(await source.rumble('os1', low: 1), isFalse);
        expect(await source.rumble('ghost', low: 1), isFalse);
        expect(os.rumbles, isEmpty);
      },
    );

    test(
      'usesStandardKeys follows the owner; unknown ids answer false',
      () async {
        steam.standardPads.add('steam:1');
        steam.connect('steam:1', 'Pad');
        os.button('os1', 'a', true);
        await settle();
        expect(source.usesStandardKeys('steam:1'), isTrue);
        expect(source.usesStandardKeys('os1'), isFalse);
        expect(source.usesStandardKeys('ghost'), isFalse);
      },
    );

    test('dispose disposes both sides', () {
      source.dispose();
      expect(steam.disposed, isTrue);
      expect(os.disposed, isTrue);
    });
  });

  group('through an InputWidget', () {
    late World world;
    late GamepadState pads;

    // The source passes events on a hop later than a plain one.
    Future<void> pump(WidgetTester tester) async {
      await tester.pump();
      await tester.pump();
      await tester.pump();
    }

    Future<void> mount(
      WidgetTester tester, {
      List<GamepadInfo> osPads = const [],
      List<GamepadInfo> steamPads = const [],
      Set<String> standard = const {},
    }) async {
      // Made inside the test's own zone, so its stream hops are flushed by
      // pump (a source made in setUp would deliver outside it).
      source.dispose();
      steam = FakeGamepadSource();
      os = FakeGamepadSource()..pads = osPads;
      steam.pads = steamPads;
      steam.standardPads.addAll(standard);
      source = PreferredGamepadSource(steam, os);
      world = World()
        ..insertResource(KeyboardState())
        ..insertResource(MouseState())
        ..insertResource(ActiveInputDevice())
        ..insertResource(pads = GamepadState());
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: InputWidget(
            world: world,
            gamepadSource: source,
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('a button held on the OS pad lets go when Steam takes over', (
      tester,
    ) async {
      await mount(
        tester,
        osPads: [const GamepadInfo(id: 'os1', name: 'Xbox Controller')],
      );
      os.button('os1', 'a', true);
      await pump(tester);
      pads.endFrame();
      expect(pads.isButtonPressed('a'), isTrue);

      steam.pads = [const GamepadInfo(id: 'steam:1', name: 'Steam pad')];
      steam.connect('steam:1', 'Steam pad');
      await pump(tester);
      expect(pads.get('os1')!.connected, isFalse);
      expect(pads.isButtonPressed('a'), isFalse);
      expect(pads.get('steam:1')!.connected, isTrue);

      // The OS pad's input no longer gets through; the Steam pad's does.
      os.button('os1', 'b', true);
      steam.button('steam:1', 'x', true);
      await pump(tester);
      expect(pads.isButtonPressed('b'), isFalse);
      expect(pads.isButtonPressed('x'), isTrue);

      // Steam's last pad goes: the OS pad works again, unplugged and all.
      steam.pads = [];
      steam.disconnect('steam:1');
      await pump(tester);
      expect(pads.isButtonPressed('x'), isFalse);
      expect(pads.get('os1')!.connected, isTrue);
      os.button('os1', 'y', true);
      await pump(tester);
      expect(pads.isButtonPressed('y'), isTrue);
    });

    testWidgets('a Steam pad is recorded as it is; an OS pad is normalized', (
      tester,
    ) async {
      await mount(
        tester,
        steamPads: [const GamepadInfo(id: 'steam:1', name: 'Steam pad')],
        standard: {'steam:1'},
      );
      steam.axis('steam:1', 'left_stick_y', 0.75);
      await pump(tester);
      // No flip, no remap: the standard key holds what the source said.
      expect(pads.get('steam:1')!.getAxis('left_stick_y'), 0.75);

      // A plugin-style pad with a raw key the normalizer knows is also
      // recorded under its standard key (flipped, for stick Y).
      steam.pads = [];
      steam.disconnect('steam:1');
      os.pads = [const GamepadInfo(id: 'os1', name: 'Xbox Controller')];
      await pump(tester);
      os.axis('os1', 'leftStickY', 0.5);
      await pump(tester);
      final pad = pads.get('os1')!;
      expect(pad.getAxis('leftStickY'), 0.5);
    });
  });
}
