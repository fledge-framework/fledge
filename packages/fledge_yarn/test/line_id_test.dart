import 'package:fledge_yarn/fledge_yarn.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a #line: ID is read off lines, choices and line-group items, never '
      'left in the text or taken for a tag', () {
    final project = YarnProject()
      ..parse(
        'title: start\n'
        '---\n'
        'Sam: Hello there. #happy #line:a1b2c3\n'
        '-> Sure. #skip #line:d4e5f6\n'
        '    Sam: Good. #line:aa0001\n'
        '-> No.\n'
        '=> Sam: One way. #line:bb0001\n'
        '=> Sam: Another. #line:bb0002\n'
        '===\n',
      );
    final lines = project.getNode('start')!.lines;
    final hello = lines[0] as DialogueLine;
    expect(hello.text, 'Hello there.');
    expect(hello.tags, ['happy']);
    expect(hello.lineId, 'a1b2c3');

    final set = lines[1] as ChoiceSet;
    final sure = set.choices.first;
    expect(sure.text, 'Sure.');
    expect(sure.tags, ['skip']);
    expect(sure.lineId, 'd4e5f6');
    expect((sure.body.single as DialogueLine).lineId, 'aa0001');
    expect(set.choices.last.lineId, isNull);
    expect(set.choices.last.text, 'No.');

    final group = lines[2] as LineGroup;
    expect(group.items.map((i) => i.line.lineId), ['bb0001', 'bb0002']);
    expect(group.items.map((i) => i.line.text), ['One way.', 'Another.']);
  });
}
