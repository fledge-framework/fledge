// Draws a phone-sized sample of the docs app's real widgets in its real
// light and dark themes, and compares it with theme.png.
//
// Regenerate from the repository root with:
//   flutter test --update-goldens docs/design/goldens/theme_test.dart
//
// It needs no network: the fonts come from ./fonts and runtime fetching is
// switched off. See docs/design/README.md.

import 'dart:io';

import 'package:fledge_docs/app/theme.dart';
import 'package:fledge_docs/widgets/markdown_content.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// google_fonts registers each weight as its own family, named
/// `<Family>_<variant>`, and points TextStyle.fontFamily at that name.
const _fonts = <String, String>{
  'Inter_regular': 'Inter-Regular.ttf',
  'Inter_500': 'Inter-Medium.ttf',
  'Inter_600': 'Inter-SemiBold.ttf',
  'Inter_700': 'Inter-Bold.ttf',
  'FiraCode_regular': 'FiraCode-Regular.ttf',
  // Plain names are google_fonts' fontFamilyFallback.
  'Inter': 'Inter-Regular.ttf',
  'FiraCode': 'FiraCode-Regular.ttf',
};

// No `##` heading: in a test, MarkdownContent draws the paragraph after a
// heading at heading size, which would misrepresent the body style.
const _sample = '''
Systems run once per tick and read the `World` through queries.

```dart
app.addSystem(MoveSystem());
```
''';

Future<void> _loadFont(String family, File file) async {
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

Future<void> _loadFonts() async {
  GoogleFonts.config.allowRuntimeFetching = false;

  final dir = (goldenFileComparator as LocalFileComparator).basedir;
  for (final entry in _fonts.entries) {
    await _loadFont(
      entry.key,
      File.fromUri(dir.resolve('fonts/${entry.value}')),
    );
  }

  // Material Icons ship with the Flutter SDK, so no copy is kept here.
  // FLUTTER_ROOT is set by the `flutter` launcher.
  final icons = File(
    '${Platform.environment['FLUTTER_ROOT']}'
    '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (!icons.existsSync()) {
    throw StateError('Material Icons font not found at ${icons.path}');
  }
  await _loadFont('MaterialIcons', icons);
}

class _Panel extends StatelessWidget {
  const _Panel({required this.theme, required this.label});

  final ThemeData theme;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: theme,
      child: Builder(
        builder: (context) {
          final t = Theme.of(context);
          return Material(
            color: t.scaffoldBackgroundColor,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: t.textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    'A Bevy-inspired ECS game framework for Flutter.',
                    style: t.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ElevatedButton(
                        onPressed: () {},
                        child: const Text('Get started'),
                      ),
                      const SizedBox(width: 8),
                      TextButton(onPressed: () {}, child: const Text('Docs')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Card: radius 12, outlined, no elevation.',
                        style: t.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  const MarkdownContent(content: _sample),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('docs theme sample', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const root = Key('root');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Column(
          key: root,
          children: [
            Expanded(
              child: _Panel(theme: FledgeTheme.light, label: 'Light theme'),
            ),
            Expanded(
              child: _Panel(theme: FledgeTheme.dark, label: 'Dark theme'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(find.byKey(root), matchesGoldenFile('theme.png'));
  });
}
