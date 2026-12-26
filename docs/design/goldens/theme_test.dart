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

// Markdown as DocsPage renders it. The `##` heading needs an entry in
// MarkdownContent.headingKeys (DocsPage builds one per h2/h3 anchor); without
// it the heading is not drawn at all. With the key, the block right after the
// heading is drawn in the heading's style: that is how MarkdownContent behaves
// in the app too (see docs/design/README.md), not an effect of the test.
const _sample = '''
## Systems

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

/// One GlobalKey for the sample's heading, keyed the way DocsPage keys it.
Map<String, GlobalKey> _headingKeys() => {
  generateAnchorId('Systems'): GlobalKey(),
};

class _Panel extends StatelessWidget {
  const _Panel({
    required this.theme,
    required this.label,
    required this.headingKeys,
  });

  final ThemeData theme;
  final String label;

  /// Anchor id to GlobalKey, as DocsPage passes to MarkdownContent. A
  /// GlobalKey can be in the tree once, so each panel gets its own map.
  final Map<String, GlobalKey> headingKeys;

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
                  MarkdownContent(content: _sample, headingKeys: headingKeys),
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
    tester.view.physicalSize = const Size(780, 1792);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    // flutter_test turns shadows off, which draws elevated buttons with a hard
    // black ring. The real app has them on.
    final shadowsWereDisabled = debugDisableShadows;
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = shadowsWereDisabled);

    const root = Key('root');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Column(
          key: root,
          children: [
            Expanded(
              child: _Panel(
                theme: FledgeTheme.light,
                label: 'Light theme',
                headingKeys: _headingKeys(),
              ),
            ),
            Expanded(
              child: _Panel(
                theme: FledgeTheme.dark,
                label: 'Dark theme',
                headingKeys: _headingKeys(),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(find.byKey(root), matchesGoldenFile('theme.png'));
  });
}
