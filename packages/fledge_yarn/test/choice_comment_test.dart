import 'package:fledge_yarn/fledge_yarn.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a comment inside a choice body or between choices is never a line', () {
    final project = YarnProject()
      ..parse(
        'title: start\n'
        '---\n'
        '-> First\n'
        '    // a writer\'s note inside the body\n'
        '    Sam: One.\n'
        '        // indented deeper still\n'
        '    Sam: Two.\n'
        '// a note between the choices\n'
        '-> Second\n'
        '    Sam: Three.\n'
        'Sam: After.\n'
        '===\n',
      );
    final lines = project.getNode('start')!.lines;
    final set = lines.first as ChoiceSet;
    expect(set.choices.map((c) => c.text), ['First', 'Second']);
    expect(
      set.choices.first.body.whereType<DialogueLine>().map((l) => l.text),
      ['One.', 'Two.'],
    );
    expect(set.choices.last.body.whereType<DialogueLine>().map((l) => l.text), [
      'Three.',
    ]);
    expect((lines.last as DialogueLine).text, 'After.');
  });
}
