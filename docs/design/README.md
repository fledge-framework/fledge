# Docs app design guide

How the Fledge docs site (`docs/`) looks today, so new screens and design drafts match it. Every value here comes from the source; if they disagree, the source wins and this file should be fixed.

![Light and dark theme sample](goldens/theme.png)

`goldens/theme.png` is drawn by `goldens/theme_test.dart` from the real theme and real widgets (see [Drawing pictures](#drawing-pictures)).

## Palette: `FledgeTheme` (`docs/lib/app/theme.dart`)

"Phantom Circuit": near-black with purple and one gold accent.

| Constant | Hex | Role |
| --- | --- | --- |
| `phantom` | `#0A0A0F` | Dark scaffold background; dark code-block header |
| `primaryColor` | `#7B2CBF` | Circuit Purple: seed colour, dark `primary`, links, active nav, logo text, feature icons |
| `secondaryColor` | `#5B21B6` | Deep Purple: dark borders and dividers (at 30% alpha), header gradient |
| `purpleLight` | `#9D4EDD` | Lilac Purple: dark text buttons, inline code text |
| `accentColor` | `#FFD700` | Signal Gold: dark `secondary` (not referenced directly elsewhere in `docs/lib`) |
| `lilac` | `#E0AAFF` | Soft Lilac (defined, not used elsewhere in `docs/lib`) |
| `surfaceDark` | `#121218` | Dark `surface`, app bar, code body, "Quick Example" band |
| `surfaceDark2` | `#1A1A24` | Dark cards; inline code background |

Light-mode code blocks use fixed slate colours: border `#CBD5E1`, header `#E2E8F0`, body `#F8FAFC`.

## Themes

Both start from `ThemeData.light/dark(useMaterial3: true)` and `copyWith`:

| | `FledgeTheme.light` | `FledgeTheme.dark` |
| --- | --- | --- |
| Colour scheme | `ColorScheme.fromSeed(seedColor: primaryColor)` | Seeded the same, with `primary: primaryColor`, `secondary: accentColor`, `surface: surfaceDark`, `onPrimary: white`, `onSecondary: phantom` |
| Scaffold | Material 3 default (a pale purple tint from the seed) | `phantom` |
| App bar | Elevation 0, scrolled 1, white background, `black87` text | Elevation 0, scrolled 1, `surfaceDark`, white text |
| Card | Elevation 0, radius 12, 1px `grey.shade200` border | Elevation 0, `surfaceDark2`, radius 12, `secondaryColor` 30% border |
| Divider | `grey.shade200`, 1px | `secondaryColor` 30%, 1px |
| Buttons | Material 3 defaults | Elevated: `primaryColor` with white text; Text: `purpleLight` |

`main.dart` uses `themeMode: ThemeMode.system`, so both themes ship.

## Typography

Inter for everything (`GoogleFonts.interTextTheme` over the Material 3 text theme), Fira Code for code. Text colour is `black87` (light) or white (dark), and body styles use that colour at 87% alpha.

| Style | Size | Weight | Line height |
| --- | --- | --- | --- |
| `displayLarge` | 48 | bold | default |
| `displayMedium` | 36 | bold | default |
| `displaySmall` | 28 | bold | default |
| `headlineLarge` | 24 | w600 | default |
| `headlineMedium` | 20 | w600 | default |
| `headlineSmall` | 18 | w600 | default |
| `bodyLarge` | 16 | regular | 1.7 |
| `bodyMedium` | 14 | regular | 1.6 |
| `labelLarge` | 14 | w500 | default |
| `FledgeTheme.codeStyle` | 14 | regular (Fira Code) | 1.5 |

Other styles (`titleLarge/Medium/Small`, `bodySmall`, `labelMedium/Small`) are the Material 3 defaults set in Inter.

How they are used: the home title is `displayLarge` with letter spacing −1; section titles are `displaySmall`; the app-bar logo is "Fledge" in `headlineMedium`, bold, `primaryColor`. Markdown uses h1 `displaySmall`, h2 `headlineLarge`, h3 `headlineMedium`, h4 `headlineSmall` (all w600 or bold, height 1.3–1.4) and `bodyLarge` at 1.7 for paragraphs. Sidebar group headings are `labelSmall`, upper-case, w700, letter spacing 1.2, 55% alpha.

`google_fonts` names each weight as its own family (`Inter_regular`, `Inter_500`, `Inter_600`, `Inter_700`, `FiraCode_regular`). A style copied with a different weight keeps its family, so for example markdown bold on `Inter_regular` is synthesised, both on the site and in the golden.

## Spacing

Multiples of 4 and 8. In `docs/lib`:
- Gaps (`SizedBox`): 4, 8, 12, 16, 24, 32, 48, 64.
- Padding: 16 and 24 all round are the most common; 8×4 and 12×8 for chips and small buttons; 16×8 for code-block headers; 16 for code bodies.
- Bands on the home page: 80 vertical (header), 64 vertical (sections), 24 horizontal.
- Docs content: 64 horizontal at ≥1200 px, else 24. Demo and Drifter pages: 64, else 32.

## Shapes

| Radius | Used for |
| --- | --- |
| 4 | Tiny chips (keyboard hint "Ctrl K"), copy button ink |
| 6 | Tab selector inside `TabbedCodeBlock`; inner clip of the grid demo canvas |
| 8 | Default: code blocks, nav items, search button, link chips, buttons |
| 12 | Cards, feature cards, search dialog, home "Quick Example" box |
| 20 | Home header pill badge |

Borders are 1px in the divider colour. The active nav item adds a 2px `primaryColor` left border on a 10% `primaryColor` fill. Blockquotes have a 4px `primaryColor` left border on a 5% fill. Cards and app bars have elevation 0. The search dialog has an explicit shadow (black 30%, blur 20, offset 0,10). Elevated buttons keep Material 3's default soft shadow, most visible in the light theme.

## Components

| Component | Path | Notes |
| --- | --- | --- |
| `MarkdownContent` | `docs/lib/widgets/markdown_content.dart` | Renders docs markdown with the style sheet above; fenced code → `CodeBlock` / `TabbedCodeBlock`. |
| `CodeBlock` | `docs/lib/widgets/code_block.dart` | Radius 8, 1px border; header with language label and "Copy" (`Icons.copy_rounded`, 14 px; turns green "Copied!" for 2 s); atom-one-dark/light highlighting on `codeStyle`. |
| `TabbedCodeBlock` | `docs/lib/widgets/tabbed_code_block.dart` | Same frame as `CodeBlock`, with tabs in the header. |
| `DocSidebar` | `docs/lib/widgets/doc_sidebar.dart` | "Documentation" title, upper-case group headings, expandable sections, active page in `primaryColor`. |
| `SearchDialog` | `docs/lib/widgets/search_dialog.dart` | Opened by `showSearchDialog`; width 60% of the screen clamped to 400–700, max height 70%, radius 12. |
| `_SearchButton` | `docs_page.dart`, `demo_page.dart` (private) | Below 600 px an icon button; at 600 px and above a field-like pill: "Search docs..." plus a "Ctrl K" chip. |
| `_FeatureCard` | `home_page.dart` (private) | 320 wide, padding 24, radius 12, 40 px `primaryColor` icon, `headlineSmall` title. |
| `_ExternalLinkChip` | `home_page.dart` (private) | Radius 8, padding 16×10, 18 px `primaryColor` icon. |
| `_NavButton` | `docs_page.dart` (private) | Previous/next page links at the foot of a doc. |

## Screens and breakpoints

| Screen | Layout |
| --- | --- |
| Home (`/`) | One scrolling column: purple gradient header (`primaryColor` → `secondaryColor` → `primaryColor` 80%) with white text, a white elevated "Get Started" and outlined white buttons; link chips; "Why Fledge?" cards in a `Wrap`; "Batteries Included"; "Quick Example" code (max width 700); a tinted call-to-action band; footer. No breakpoints: `Wrap` reflows. |
| Docs (`/docs/:section/:page`) | App bar (logo, search, links). ≥768: sidebar 280 wide on the left; <768: sidebar in a `Drawer`. ≥1200: table of contents 240 wide on the right with a left divider. Content max width 800. |
| Grid demo (`/demo/grid-game`) | Same frame as Docs: sidebar from 768, table of contents 240 wide from 1200, content max width 900. |
| Drifter (`/demo/drifter`) | Sidebar from 768, content max width 900, padding 64 from 1200. |

Breakpoints are read from `MediaQuery.of(context).size.width`: **600** (search button), **768** (sidebar vs drawer), **1200** (right-hand panel, wider padding).

## Drawing pictures

Design drafts draw their pictures the same way `goldens/theme_test.dart` does: a widget test that pumps real `docs/lib` widgets inside `FledgeTheme.light` or `.dark` and compares with a PNG.

Create or update the picture from the repository root:

```bash
flutter test --update-goldens docs/design/goldens/theme_test.dart
```

Check it without `--update-goldens`; a mismatch writes a `failures/` folder next to the test (don't commit it). Open the PNG afterwards and look at it.

Offline font setup (copy this for new picture tests):
1. Set `GoogleFonts.config.allowRuntimeFetching = false`, so nothing is ever downloaded.
2. Load each file in `goldens/fonts/` with `FontLoader` under the **variant** family name `google_fonts` uses: `Inter_regular`, `Inter_500`, `Inter_600`, `Inter_700`, `FiraCode_regular`, plus plain `Inter` and `FiraCode` as fallbacks. Loading them only as `Inter` gives boxes, because styles ask for `Inter_700` and the like.
3. Find the font folder from `(goldenFileComparator as LocalFileComparator).basedir`, so the test works from any directory.
4. Load Material Icons from the Flutter SDK: `$FLUTTER_ROOT/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf` (the `flutter` command sets `FLUTTER_ROOT`).
5. Set `debugDisableShadows = false` and restore the old value in `addTearDown`. `flutter_test` turns shadows off, which draws an elevated button with a hard black ring instead of its soft shadow.
6. Set a phone surface and reset it in `addTearDown`. The sample uses `tester.view.physicalSize = Size(780, 1792)` with `devicePixelRatio = 2`, a 390×896 logical screen; the PNG is 390×896.
7. Give `MarkdownContent` the same `headingKeys` as `DocsPage`: one `GlobalKey` per `##`/`###` heading, keyed by `generateAnchorId(headingText)`. Without a key the heading is not drawn at all. A `GlobalKey` can be in the tree only once, so each panel needs its own map.

Expect `google_fonts` to print "Error: google_fonts was unable to load font … allowRuntimeFetching is false …" lines. They are harmless: the fonts were already registered by `FontLoader`, and the test passes. The count is not fixed. `google_fonts` forgets a font when its own load fails and tries again whenever a style for it is built, and the messages only appear once the test yields to real time (the golden comparison does). `theme_test.dart` printed 5, one per font file, on every run we checked (with and without `--update-goldens`). Another test that builds the theme on several pumps and waits between them printed 2 per Inter weight. To prove text is real, remove the font loading and confirm the test fails with every letter drawn as a box.

Limits:
- Pictures are drawn on Linux; macOS and Windows render text slightly differently, so regenerate on Linux.
- The test lives outside `docs/test/`, so `flutter test` in `docs/` and CI don't run it.
- Don't tap `CodeBlock`'s copy button in a picture test: it starts a 2-second timer.
- Known quirk, not caused by the test: when `MarkdownContent` is given a key for a heading, the first block after that `##`/`###` heading (paragraph, paragraph with inline code, or list) is drawn in the heading's style (about 24 px, w600) instead of the body style; the next block is normal. It reproduces with the production widget and the `DocsPage` key setup, so the picture shows it: see the large "Systems run once per tick…" line under the heading. It comes from `HeadingBuilder` in `docs/lib/widgets/markdown_content.dart`, which was left unchanged. Body text is normally `bodyLarge` (16 px, 1.7); don't copy the large line as the intended body style.
