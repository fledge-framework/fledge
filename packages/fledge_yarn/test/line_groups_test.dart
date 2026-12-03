import 'dart:math' as math;

import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:fledge_yarn/fledge_yarn.dart';
import 'package:flutter_test/flutter_test.dart';

// Line groups (`=>`), `<<once>>`, and the functions `visited`,
// `visited_count` and `dice`, with a LineHistory that can outlast a runner.

/// The lines [node] says, start to end, picking the first choice whenever
/// choices come up.
List<String> say(
  YarnProject project,
  String node, {
  required LineHistory history,
  VariableStorage? storage,
  int seed = 1,
}) {
  final said = <String>[];
  final runner = DialogueRunner(
    project: project,
    variableStorage: storage ?? VariableStorage(),
    history: history,
    random: math.Random(seed),
    onLine: (line) => said.add(line.text),
  );
  runner.startNode(node);
  for (var i = 0; i < 50 && runner.state != DialogueRunnerState.ended; i++) {
    if (runner.isWaitingForChoice) {
      runner.selectChoice(0);
    } else {
      runner.advance();
    }
  }
  return said;
}

void main() {
  test('a line group says one line each time, the least seen first, so '
      'every line comes round before any repeats', () {
    final project = YarnProject()
      ..parse('''
title: talk
---
=> Merle: One.
=> Merle: Two.
=> Merle: Three.
Merle: Always.
===
''');
    final history = MemoryLineHistory();
    final first = [
      for (var i = 0; i < 3; i++) say(project, 'talk', history: history),
    ];
    for (final lines in first) {
      expect(lines, hasLength(2));
      expect(lines.last, 'Always.');
    }
    expect({for (final l in first) l.first}, {'One.', 'Two.', 'Three.'});
    // A fourth time, it starts the round again.
    expect([
      'One.',
      'Two.',
      'Three.',
    ], contains(say(project, 'talk', history: history).first));
  });

  test("a line's condition must hold; its body follows it; none holding "
      'says nothing', () {
    final project = YarnProject()
      ..parse(r'''
title: talk
---
=> Merle: Dusty out. <<if $storm>>
    Merle: Stay in, friend.
=> Merle: Fine morning. <<if not $storm>>
Merle: Anyway.
===
''');
    final storage = VariableStorage()..setBool('storm', true);
    expect(
      say(project, 'talk', history: MemoryLineHistory(), storage: storage),
      ['Dusty out.', 'Stay in, friend.', 'Anyway.'],
    );
    storage.setBool('storm', false);
    expect(
      say(project, 'talk', history: MemoryLineHistory(), storage: storage),
      ['Fine morning.', 'Anyway.'],
    );
    final none = YarnProject()
      ..parse(r'''
title: talk
---
=> Merle: Only in a storm. <<if $storm>>
Merle: Anyway.
===
''');
    expect(say(none, 'talk', history: MemoryLineHistory(), storage: storage), [
      'Anyway.',
    ]);
  });

  test('a once block plays the first time (its condition holding), then its '
      'else branch', () {
    final project = YarnProject()
      ..parse(r'''
title: talk
---
<<once if $met>>
    Merle: First time, partner.
<<else>>
    Merle: Again.
<<endonce>>
<<once>>
    Merle: Just once.
<<endonce>>
Merle: End.
===
''');
    final history = MemoryLineHistory();
    final storage = VariableStorage()..setBool('met', false);
    expect(say(project, 'talk', history: history, storage: storage), [
      'Again.',
      'Just once.',
      'End.',
    ], reason: 'the condition did not hold, so it waits');
    storage.setBool('met', true);
    expect(say(project, 'talk', history: history, storage: storage), [
      'First time, partner.',
      'End.',
    ]);
    expect(say(project, 'talk', history: history, storage: storage), [
      'Again.',
      'End.',
    ]);
  });

  test('visited, visited_count and dice; the history outlasts the runner', () {
    final project = YarnProject()
      ..parse(r'''
title: a
---
<<if visited("b")>>
Merle: Been to b {visited_count("b")} times.
<<else>>
Merle: Never been to b.
<<endif>>
<<if dice(6) >= 1 and dice(6) <= 6>>
Merle: Dice in range.
<<endif>>
===
title: b
---
Merle: In b.
===
''');
    final history = MemoryLineHistory();
    expect(say(project, 'a', history: history), [
      'Never been to b.',
      'Dice in range.',
    ]);
    say(project, 'b', history: history);
    say(project, 'b', history: history);
    expect(say(project, 'a', history: history).first, 'Been to b 2 times.');
  });

  test('an unknown function is a malformed condition (false), not a crash', () {
    final storage = VariableStorage();
    expect(storage.evaluateCondition('nope(1)'), isFalse);
    storage.registerFunction('twice', (args) => (args[0] as num) * 2);
    expect(storage.evaluateCondition('twice(2) == 4'), isTrue);
  });

  test("visited() counts a node once it's been left, as Yarn Spinner does: "
      'false inside its own first visit', () {
    final project = YarnProject()
      ..parse(r'''
title: merle
---
<<if visited("merle")>>
Merle: Back again.
<<else>>
Merle: Nice to meet you.
<<endif>>
===
''');
    final history = MemoryLineHistory();
    expect(say(project, 'merle', history: history), ['Nice to meet you.']);
    expect(say(project, 'merle', history: history), ['Back again.']);
    expect(history.visits('merle'), 2);
  });

  test('a function that throws makes a false condition, never an error; '
      'dice takes a number written as text', () {
    final storage = VariableStorage()
      ..registerFunction('boom', (args) => throw StateError('no'));
    expect(storage.evaluateCondition('boom() == 1'), isFalse);
    DialogueRunner(
      project: YarnProject(),
      variableStorage: storage,
      random: math.Random(1),
    );
    expect(storage.evaluateCondition('dice("6") >= 1'), isTrue);
  });

  test('and/or skip the side that cannot change the result: its functions '
      'are not called', () {
    var calls = 0;
    final storage = VariableStorage()
      ..registerFunction('count', (args) {
        calls++;
        return true;
      });
    expect(storage.evaluateCondition('false and count()'), isFalse);
    expect(storage.evaluateCondition('true or count() > 5'), isTrue);
    expect(calls, 0);
    expect(storage.evaluateCondition('true and count()'), isTrue);
    expect(calls, 1);
  });

  test("the runner's functions never replace a game's own", () {
    final storage = VariableStorage()..registerFunction('dice', (args) => 99);
    DialogueRunner(project: YarnProject(), variableStorage: storage);
    expect(storage.evaluateCondition('dice(6) == 99'), isTrue);
  });

  test('a once block keeps its played mark when another is added above it '
      '(keyed by its own text, not its place)', () {
    const second = '''
<<once>>
Merle: Second.
<<endonce>>
''';
    final history = MemoryLineHistory();
    final before = YarnProject()..parse('title: n\n---\n$second===\n');
    expect(say(before, 'n', history: history), ['Second.']);
    final after = YarnProject()
      ..parse(
        'title: n\n---\n<<once>>\nMerle: New.\n<<endonce>>\n$second===\n',
      );
    expect(say(after, 'n', history: history), ['New.']);
  });

  test("a line group's body can sit at any deeper indent", () {
    final project = YarnProject()
      ..parse('''
title: n
---
=> Merle: One.
  Merle: And its follow-up.
===
''');
    expect(say(project, 'n', history: MemoryLineHistory()), [
      'One.',
      'And its follow-up.',
    ]);
  });

  test('the dialogue plugin keeps one history for the session; a game may '
      'give its own', () {
    final app = App()
      ..addPlugin(YarnPlugin())
      ..addPlugin(DialogueCorePlugin());
    expect(app.world.getResource<LineHistory>(), isA<MemoryLineHistory>());
  });
}
