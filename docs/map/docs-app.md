# Docs app map

`docs/` is the Flutter web app `fledge_docs`: the landing page, the documentation and two interactive demos, hosted on Firebase (`docs/firebase.json`). `docs/README.md` has the authoring rules; this file is the code layout. The look is in [../design/README.md](../design/README.md).

## Entry and routing

| File | Symbols that matter |
| --- | --- |
| `lib/main.dart` | `main()` calls `usePathUrlStrategy()` then `runApp(FledgeDocsApp())`. `FledgeDocsApp` is a `MaterialApp.router` with `theme: FledgeTheme.light`, `darkTheme: FledgeTheme.dark`, `themeMode: ThemeMode.system`. |
| `lib/app/router.dart` | `router` (`GoRouter`), with routes `/`, `/docs/:section/:page` (plus `#fragment`), `/demo/grid-game`, `/demo/drifter`. `docsRedirect()` handles `/docs`, bare section URLs and `legacyRedirects` (pre-0.6 URLs that published READMEs still link to). `fledgePackages`. `DocNavigation.sections`: a list of `NavSection` (groups Learn, Core, Engine, Features, More) of `NavPage`s; a page with `externalUrl` links out. |
| `lib/app/theme.dart` | `FledgeTheme`: colours, `light`, `dark`, `codeStyle`. |
| `lib/app/version.dart` | `kFledgeVersion` (`'0.8.2'`), rewritten by `scripts/release.dart`. |

Material comes from `package:material_ui/material_ui.dart` throughout, never `package:flutter/material.dart`.

## Pages (`lib/pages/`)

| File | Widget | What it does |
| --- | --- | --- |
| `home_page.dart` | `HomePage` (stateless) | Scrolling landing page: gradient header, external links, "Why Fledge?" feature cards, "Batteries Included" package groups, "Quick Example" (code from `lib/samples/home_example.dart` via `rootBundle`), call to action, footer. |
| `docs_page.dart` | `DocsPage` | Loads `assets/docs/<section>/<page>.md` with `rootBundle`, strips HTML comments, renders `MarkdownContent`, builds heading keys and a table of contents, prev/next buttons, search button; Ctrl/Cmd+K or `/` opens search. |
| `demo_page.dart` | `DemoPage` | The grid-game demo plus explanatory sections; shows the demo's source files (`lib/demos/grid_game/*.dart`, loaded as assets) in `CodeBlock`s. |
| `drifter_page.dart` | `DrifterPage` | Embeds `package:drifter_example/game_widget.dart` from `examples/drifter`. |

## Widgets (`lib/widgets/`)

| File | Symbols |
| --- | --- |
| `markdown_content.dart` | `MarkdownContent` (wraps `flutter_markdown`'s `MarkdownBody`, selectable), `CodeBlockBuilder` (fenced blocks → `CodeBlock`, or `TabbedCodeBlock` for ```` ```<lang>-tabs ```` with `// @tab Label` markers), `HeadingBuilder`, `generateAnchorId()`, `stripHtmlComments()`. |
| `code_block.dart` | `CodeBlock`: language header, copy button, `highlight`-based syntax colouring with atom-one themes. |
| `tabbed_code_block.dart` | `TabbedCodeBlock`, `CodeTab`. |
| `doc_sidebar.dart` | `DocSidebar` built from `DocNavigation`: group headings, expandable sections, active page highlight. |
| `search_dialog.dart` | `SearchDialog` and `showSearchDialog(context)` (a `showDialog` with a `Colors.black54` barrier); keyboard navigation of results. |

## State

There is no app-wide state store (no Provider, Riverpod or Bloc; none is in `docs/pubspec.yaml`). State is:
- the URL, held by `go_router`;
- widget-local `State` + `setState` (`DocsPage` content and loading, sidebar expansion, `CodeBlock` "Copied!" flag, search query and selection);
- `SearchService.instance` (`lib/services/search_service.dart`), a lazy singleton that loads every nav page through `rootBundle` once (`loadIndex()`) and answers `search(query)`.

## Demos and content

- `lib/demos/grid_game/`: a small Fledge game (`components.dart`, `resources.dart`, `systems.dart`, `extraction.dart`, `grid_game_painter.dart`, `grid_game_widget.dart`). It creates its own `App` because it is embedded in a page.
- `assets/docs/<section>/`: ten sections (`getting-started`, `ecs`, `scheduling`, `app`, `rendering`, `ui`, `platform`, `gameplay`, `networking`, `examples`), each listed as an asset folder in `docs/pubspec.yaml`.
- `web/`: `index.html`, `manifest.json`, `robots.txt`, `sitemap.xml`.

## Checks

| File | Checks |
| --- | --- |
| `tool/check_snippets.dart` | Every ```` ```dart ```` block in `assets/docs/**.md`, the root README and package READMEs analyzes against current packages (```` ```dart fragment ```` is skipped); `fledge_*` pins match the workspace version. |
| `test/navigation_test.dart` | Nav ↔ markdown files ↔ pubspec asset folders ↔ `web/sitemap.xml` stay in step; legacy URLs land on real pages. |
| `test/grid_game_test.dart` | Demo pause/resume and its declared system order. |
| `test/widget_test.dart` | `FledgeDocsApp` builds. |
| `design/goldens/theme_test.dart` | The theme picture (see the design guide). Not under `test/`, so `flutter test` in `docs/` and CI don't run it. |
