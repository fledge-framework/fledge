import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:fledge_yarn/fledge_yarn.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dialogue_harness.dart';

// The core DialogueBoxWidget (presentation only: reads DialogueState,
// reports taps through callbacks).

void main() {
  late DialogueHarness h;
  late int advances;
  late List<int> selected;
  late List<int> hovered;

  setUp(() {
    h = DialogueHarness();
    advances = 0;
    selected = [];
    hovered = [];
  });

  Future<void> pumpBox(
    WidgetTester tester, {
    String? Function(String)? speakerLabel,
    Widget? headerTrailing,
    DialoguePortraitBuilder? portraitBuilder,
    Widget? footer,
    DialogueBoxTheme theme = const DialogueBoxTheme(),
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          // At most 600 wide, as a game's screen gives it: the box fills it.
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: DialogueBoxWidget(
              state: h.state,
              theme: theme,
              speakerLabel: speakerLabel,
              headerTrailing: headerTrailing,
              portraitBuilder: portraitBuilder,
              footer: footer,
              onAdvance: () => advances++,
              onChoiceSelected: selected.add,
              onChoiceHovered: hovered.add,
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('nothing without an active dialogue', (tester) async {
    await pumpBox(tester);
    expect(find.byKey(DialogueBoxWidget.boxKey), findsNothing);
  });

  testWidgets('nothing while the dialogue is held on a command (no line '
      'yet): a cutscene’s opening shows no empty box', (tester) async {
    registerHoldingCommand(h.commands, h.world, 'hold', (_) => 'beat');
    h.project.parse('''
title: Held
---
<<hold>>
Guide: After the beat.
===
''');
    await h.start('Held');
    await h.ticks(2);
    expect(h.state.isActive, isTrue);
    expect(h.state.isHeld, isTrue);
    await pumpBox(tester);
    expect(find.byKey(DialogueBoxWidget.boxKey), findsNothing);

    await h.request(const DialogueHoldReleased('beat'));
    await h.ticks(2, 1);
    await pumpBox(tester);
    expect(find.byKey(DialogueBoxWidget.boxKey), findsOneWidget);
    expect(find.text('After the beat.'), findsOneWidget);
  });

  /// The typed part of the line on screen (the rest is laid out too, in a
  /// transparent span after it).
  String shownText(WidgetTester tester) {
    final text = tester.widget<Text>(find.byKey(DialogueBoxWidget.textKey));
    final spans = (text.textSpan! as TextSpan).children!;
    return (spans.first as TextSpan).text!;
  }

  Size boxSize(WidgetTester tester) =>
      tester.getSize(find.byKey(DialogueBoxWidget.boxKey));

  testWidgets('the box keeps one size while a line types: the whole line is '
      'laid out from the first letter, wrapped as it will be', (tester) async {
    h.project.parse('''
title: long_line
---
Guide: A line long enough to wrap over several lines of the box, so that a box which grew with its text would get taller as well as wider while it types.
===
''');
    // No minimum height and no continue hint: only the text sizes the box.
    const theme = DialogueBoxTheme(textMinHeight: 0, continueHint: null);
    await h.start('long_line');
    await pumpBox(tester, theme: theme);
    final line = h.state.currentLine!.text;
    expect(h.state.visibleCharacterCount, lessThan(5));
    final size = boxSize(tester);
    final textSize = tester.getSize(find.byKey(DialogueBoxWidget.textKey));
    expect(size.width, 600, reason: 'the box fills its width from the start');
    expect(
      textSize.height,
      greaterThan(3 * theme.textStyle.fontSize!),
      reason: 'the untyped rest already takes its lines',
    );
    var steps = 0;
    while (!h.state.isLineComplete) {
      await h.tick(0.1);
      await pumpBox(tester, theme: theme);
      expect(boxSize(tester), size, reason: shownText(tester));
      expect(
        tester.getSize(find.byKey(DialogueBoxWidget.textKey)),
        textSize,
        reason: shownText(tester),
      );
      steps++;
    }
    expect(steps, greaterThan(3), reason: 'it typed in several steps');
    expect(shownText(tester), line);
  });

  testWidgets('with contentMinHeight a line without a portrait gets the same '
      'box as one with a portrait, typing or typed', (tester) async {
    const theme = DialogueBoxTheme(contentMinHeight: 128);
    // A portrait for a speaker's lines, none for narration.
    Widget? portrait(BuildContext context, DialogueLine line) =>
        line.character == null
        ? null
        : const SizedBox.square(key: ValueKey('portrait'), dimension: 128);

    await h.start('intro');
    await h.tick(1);
    await pumpBox(tester, theme: theme, portraitBuilder: portrait);
    expect(find.byKey(const ValueKey('portrait')), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    final withPortrait = boxSize(tester);

    h = DialogueHarness();
    await h.start('narration');
    await pumpBox(tester, theme: theme, portraitBuilder: portrait);
    expect(h.state.currentLine!.character, isNull);
    expect(find.byKey(const ValueKey('portrait')), findsNothing);
    expect(h.state.isLineComplete, isFalse);
    expect(boxSize(tester), withPortrait, reason: 'typing, no portrait');

    await h.tick(1);
    await pumpBox(tester, theme: theme, portraitBuilder: portrait);
    expect(find.text('Continue'), findsOneWidget);
    expect(boxSize(tester), withPortrait, reason: 'typed, no portrait');
  });

  testWidgets('shows the speaker from the line and the typed text', (
    tester,
  ) async {
    await h.start('intro');
    await h.tick(0.1);
    await pumpBox(tester);
    expect(
      tester.widget<Text>(find.byKey(DialogueBoxWidget.speakerKey)).data,
      'Guide',
    );
    expect(shownText(tester), 'Hell');
    expect(
      find.text('Hello there!'),
      findsOneWidget,
      reason: 'the whole line is laid out, the rest transparent',
    );
    expect(
      find.text('Continue').hitTestable(),
      findsNothing,
      reason: 'still typing: its row kept, not drawn',
    );

    await h.tick(1);
    await pumpBox(tester);
    expect(shownText(tester), 'Hello there!');
    expect(find.text('Hello there!'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('continueHintBuilder draws the hint itself', (tester) async {
    await h.start('intro');
    await h.tick(1);
    await pumpBox(
      tester,
      theme: DialogueBoxTheme(
        continueHint: 'A: continue',
        continueHintBuilder: (context, hint, style) =>
            Text('[$hint]', key: const ValueKey('custom-hint'), style: style),
      ),
    );
    expect(find.byKey(const ValueKey('custom-hint')), findsOneWidget);
    expect(find.text('[A: continue]'), findsOneWidget);
    expect(find.text('A: continue'), findsNothing);
  });

  testWidgets('no footer slot by default', (tester) async {
    await h.start('intro');
    await h.tick(1);
    await pumpBox(tester);
    expect(find.byKey(DialogueBoxWidget.footerKey), findsNothing);
  });

  testWidgets('the footer shows while the line types, once it is typed and '
      'while a choice is pending, under the continue hint', (tester) async {
    const footer = Text('ready (0 of 2)');
    await h.start('intro');
    await h.tick(0.1);
    await pumpBox(tester, footer: footer);
    expect(shownText(tester), 'Hell');
    expect(
      find.text('Continue').hitTestable(),
      findsNothing,
      reason: 'still typing: its row kept, not drawn',
    );
    expect(find.text('ready (0 of 2)'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(DialogueBoxWidget.footerKey),
        matching: find.text('ready (0 of 2)'),
      ),
      findsOneWidget,
    );

    await h.tick(1);
    await pumpBox(tester, footer: footer);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('ready (0 of 2)'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('ready (0 of 2)')).dy,
      greaterThan(tester.getBottomLeft(find.text('Continue')).dy - 0.01),
      reason: 'the footer sits under the continue hint',
    );

    await h.advanceLine();
    await h.advanceLine();
    expect(h.state.isWaitingForChoice, isTrue);
    await pumpBox(tester, footer: footer);
    expect(find.byKey(DialogueChoiceList.optionKey(0)), findsOneWidget);
    expect(find.text('ready (0 of 2)'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('ready (0 of 2)')).dy,
      greaterThan(
        tester.getBottomLeft(find.byKey(DialogueChoiceList.optionKey(2))).dy -
            0.01,
      ),
      reason: 'the footer sits under the choices',
    );
  });

  testWidgets('the footer takes the theme’s footer style, else the continue '
      'hint’s, unless it sets its own', (tester) async {
    await h.start('intro');
    TextStyle styleOf(String text) => tester
        .widget<RichText>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        )
        .text
        .style!;

    await pumpBox(tester, footer: const Text('status'));
    expect(
      styleOf('status').color,
      const DialogueBoxTheme().continueHintStyle.color,
    );

    await pumpBox(
      tester,
      footer: const Text('status'),
      theme: const DialogueBoxTheme(
        footerStyle: TextStyle(fontSize: 11, color: Color(0xFF00FF00)),
      ),
    );
    expect(styleOf('status').color, const Color(0xFF00FF00));
    expect(styleOf('status').fontSize, 11);

    await pumpBox(
      tester,
      footer: const Text('status', style: TextStyle(color: Color(0xFFFF0000))),
      theme: const DialogueBoxTheme(
        footerStyle: TextStyle(color: Color(0xFF00FF00)),
      ),
    );
    expect(styleOf('status').color, const Color(0xFFFF0000));
  });

  testWidgets('speakerLabel resolves the display name; narration has no '
      'speaker', (tester) async {
    await h.start('intro');
    await pumpBox(tester, speakerLabel: (c) => c.toUpperCase());
    expect(find.text('GUIDE'), findsOneWidget);

    h = DialogueHarness();
    await h.start('narration');
    await pumpBox(tester);
    expect(find.byKey(DialogueBoxWidget.speakerKey), findsNothing);
  });

  testWidgets('portrait slot and header trailing widget', (tester) async {
    await h.start('intro');
    await pumpBox(
      tester,
      headerTrailing: const Text('meta'),
      portraitBuilder: (context, line) =>
          Text('portrait:${line.character}', key: const ValueKey('p')),
    );
    expect(find.text('meta'), findsOneWidget);
    expect(find.text('portrait:Guide'), findsOneWidget);
  });

  testWidgets('tapping the box reports an advance', (tester) async {
    await h.start('intro');
    await pumpBox(tester);
    await tester.tap(find.byKey(DialogueBoxWidget.boxKey));
    expect(advances, 1);
  });

  testWidgets('a pointer moving onto an option reports it', (tester) async {
    await h.start('intro');
    await h.advanceLine();
    await h.advanceLine();
    await pumpBox(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(
      tester.getCenter(find.byKey(DialogueChoiceList.optionKey(1))),
    );
    await tester.pump();
    expect(hovered, [1]);
    await mouse.moveTo(
      tester.getCenter(find.byKey(DialogueChoiceList.optionKey(0))),
    );
    await tester.pump();
    expect(hovered, [1, 0]);
  });

  testWidgets('with a choice pending: options with the highlight; tapping '
      'one reports it, tapping the box does not advance', (tester) async {
    await h.start('skip_chain');
    await h.request(const DialogueSkipRequested());
    await h.request(const DialogueCursorMoved(1));
    await pumpBox(tester);
    expect(find.text('Three.'), findsOneWidget);
    expect(find.text('Go on'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);

    await tester.tap(find.byKey(DialogueChoiceList.optionKey(0)));
    expect(selected, [0]);
    await tester.tap(find.text('Three.'));
    expect(advances, 0);

    h = DialogueHarness();
    await h.start('intro');
    await h.advanceLine();
    await h.advanceLine();
    await h.request(const DialogueCursorMoved(1));
    await pumpBox(tester);
    // The highlighted option has the cursor arrow.
    final arrow = find.byIcon(Icons.arrow_right);
    expect(arrow, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(DialogueChoiceList.optionKey(1)),
        matching: arrow,
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Say nothing'));
    expect(selected, [0, 2]);
  });

  testWidgets('a tap sent as DialogueAdvanceRequested advances the '
      'dialogue (what a game screen does)', (tester) async {
    await h.start('intro');
    await h.tick(1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DialogueBoxWidget(
            state: h.state,
            onAdvance: () => h.send(const DialogueAdvanceRequested()),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(DialogueBoxWidget.boxKey));
    await h.tick();
    expect(h.state.currentLine!.text, 'Pick one.');
  });

  testWidgets('the box keeps its size when the continue hint shows', (
    tester,
  ) async {
    Size boxSize() => tester.getSize(find.byKey(DialogueBoxWidget.boxKey));
    await h.start('intro');
    await h.tick(0.1);
    await pumpBox(tester);
    final typing = boxSize();
    await h.tick(1);
    await pumpBox(tester);
    expect(find.text('Continue').hitTestable(), findsOneWidget);
    expect(boxSize(), typing);
  });

  testWidgets('choicePlacement.above: the options in their own box directly '
      'above the line\'s, which keeps one size', (tester) async {
    const theme = DialogueBoxTheme(
      choicePlacement: DialogueChoicePlacement.above,
    );
    Size boxSize() => tester.getSize(find.byKey(DialogueBoxWidget.boxKey));
    await h.start('intro');
    await h.advanceLine();
    await h.tick(0.05);
    expect(h.state.isLineComplete, isFalse, reason: 'still typing');
    await pumpBox(tester, theme: theme);
    expect(find.byKey(DialogueBoxWidget.choiceBoxKey), findsNothing);
    final typing = boxSize();
    await h.tick(1);
    await pumpBox(tester, theme: theme);
    expect(boxSize(), typing, reason: 'typed');

    await h.advanceLine();
    expect(h.state.isWaitingForChoice, isTrue);
    await pumpBox(tester, theme: theme);
    expect(boxSize(), typing, reason: 'with the options up');
    final options = find.byKey(DialogueBoxWidget.choiceBoxKey);
    expect(options, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(DialogueBoxWidget.boxKey),
        matching: find.byKey(DialogueChoiceList.optionKey(0)),
      ),
      findsNothing,
      reason: 'not in the line\'s box',
    );
    expect(
      find.descendant(
        of: options,
        matching: find.byKey(DialogueChoiceList.optionKey(2)),
      ),
      findsOneWidget,
    );
    expect(
      tester.getBottomLeft(options).dy,
      lessThan(tester.getTopLeft(find.byKey(DialogueBoxWidget.boxKey)).dy),
      reason: 'above the line\'s box',
    );
    expect(
      tester.getSize(options).width,
      boxSize().width,
      reason: 'as wide as the line\'s box',
    );
    expect(find.text('Pick one.'), findsOneWidget, reason: 'the line stays');
    expect(find.text('Continue').hitTestable(), findsNothing);
    // The options are still picked and hovered through the callbacks.
    await tester.tap(find.byKey(DialogueChoiceList.optionKey(1)));
    expect(selected, [1]);
    await tester.tap(find.byKey(DialogueBoxWidget.boxKey));
    expect(advances, 0);
  });

  testWidgets('scale multiplies the text, the frame and the box\'s own '
      'lengths', (tester) async {
    double fontOf(String text) => tester
        .widget<RichText>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        )
        .text
        .style!
        .fontSize!;
    await h.start('intro');
    await h.tick(1);
    await pumpBox(tester, theme: const DialogueBoxTheme(textMinHeight: 0));
    final plain = tester.getSize(find.byKey(DialogueBoxWidget.boxKey));
    expect(fontOf('Hello there!'), 13);
    expect(fontOf('Guide'), 14);

    await pumpBox(
      tester,
      theme: const DialogueBoxTheme(textMinHeight: 0, scale: 2),
    );
    expect(fontOf('Hello there!'), 26);
    expect(fontOf('Guide'), 28);
    expect(fontOf('Continue'), 20);
    final scaled = tester.getSize(find.byKey(DialogueBoxWidget.boxKey));
    expect(scaled.height, closeTo(plain.height * 2, 4));
    expect(tester.widget<Icon>(find.byIcon(Icons.arrow_forward)).size, 24);

    // Its options too.
    await h.advanceLine();
    await h.advanceLine();
    await pumpBox(
      tester,
      theme: const DialogueBoxTheme(textMinHeight: 0, scale: 2),
    );
    expect(fontOf('Say nothing'), 24);
    expect(tester.widget<Icon>(find.byIcon(Icons.arrow_right)).size, 32);
  });
}
