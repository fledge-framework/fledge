import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:fledge_input/fledge_input.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_gamepad_source.dart';

// A source that knows a pad's family for sure (Steam Input knows the real
// controller behind its virtual pad) says so in `GamepadInfo.family`; it is
// stored on the pad and used before guessing from the name.
void main() {
  late FakeGamepadSource source;
  late ActiveInputDevice device;
  late GamepadState pads;

  Future<void> mount(WidgetTester tester) async {
    device = ActiveInputDevice();
    final world = World()
      ..insertResource(KeyboardState())
      ..insertResource(MouseState())
      ..insertResource(pads = GamepadState())
      ..insertResource(device)
      ..insertResource(GamepadRumble(device: device));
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

  setUp(() => source = FakeGamepadSource());

  test('connect keeps a family when given none, and bumps the version', () {
    final state = GamepadState();
    state.connect('p', name: 'Pad', family: GamepadFamily.nintendo);
    final before = state.version;
    expect(state.get('p')!.family, GamepadFamily.nintendo);
    state.connect('p', name: 'Pad');
    expect(state.get('p')!.family, GamepadFamily.nintendo);
    expect(state.version, before);
    state.connect('p', family: GamepadFamily.playStation);
    expect(state.get('p')!.family, GamepadFamily.playStation);
    expect(state.version, greaterThan(before));
  });

  testWidgets('a hinted family beats the name', (tester) async {
    source.pads = [
      const GamepadInfo(
        id: 'p1',
        name: 'Generic Pad',
        family: GamepadFamily.playStation,
      ),
    ];
    await mount(tester);
    source.button('p1', 'a', true);
    await tester.pump();
    expect(device.family, GamepadFamily.playStation);

    // A later listing without the hint keeps what was known.
    source.pads = [const GamepadInfo(id: 'p1', name: 'Generic Pad')];
    source.connect('p1', 'Generic Pad');
    await tester.pump();
    await tester.pump();
    expect(pads.get('p1')!.family, GamepadFamily.playStation);
    expect(device.family, GamepadFamily.playStation);
  });

  testWidgets('a hint arriving after the connect updates the active family', (
    tester,
  ) async {
    await mount(tester);
    source.connect('p1', 'Pad');
    source.button('p1', 'a', true);
    await tester.pump();
    expect(device.family, GamepadFamily.generic);

    final version = pads.version;
    source.pads = [
      const GamepadInfo(id: 'p1', name: 'Pad', family: GamepadFamily.nintendo),
    ];
    source.connect('p1', 'Pad');
    await tester.pump();
    await tester.pump();
    expect(device.family, GamepadFamily.nintendo);
    expect(pads.version, greaterThan(version));
  });

  testWidgets('with no hint the name and vendor still decide', (tester) async {
    source.pads = [
      const GamepadInfo(
        id: 'p1',
        name: 'DualSense Wireless Controller',
        vendorId: 0x054C,
      ),
    ];
    await mount(tester);
    source.button('p1', 'a', true);
    await tester.pump();
    expect(device.family, GamepadFamily.playStation);
  });

  testWidgets('a standard-keys pad is recorded as it is, a plain one is '
      'normalized', (tester) async {
    source.standardPads.add('std');
    await mount(tester);
    source.axis('std', 'left_stick_y', 0.75);
    source.axis('plain', 'leftStickY', 0.5);
    await tester.pump();
    expect(pads.get('std')!.getAxis('left_stick_y'), 0.75);
    // The plain pad's raw key is kept, and the normalizer adds the
    // standard one (stick Y flipped to +down).
    expect(pads.get('plain')!.getAxis('leftStickY'), 0.5);
  });
}
