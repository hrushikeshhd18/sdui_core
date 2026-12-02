<p align="center">
  <img src="https://raw.githubusercontent.com/hrushikeshhd18/sdui_core/main/assets/logo.png" alt="sdui_core" height="120" />
</p>

# sdui_core

A server-driven UI toolkit for Flutter that renders native widget trees from structured JSON payloads.

`sdui_core` fetches layout JSON over a pluggable HTTP transport, validates and parses it into an immutable node tree, optionally caches responses by URL and user/header scope, and maps node types to Flutter widgets while routing gestures through an action registry.

## Features

- **Pre-registered widget sets**: 57 built-in node builders across core layout/display (`createCoreWidgets`), Material (`createMaterialWidgets`), Cupertino (`createCupertinoWidgets`), and form inputs (`createFormWidgets`).
- **Validation and parsing**: Pre-parse structural validation (`SduiValidator`) for schema `1.0` and `2.0`, v1-to-v2 migration (`SduiSchemaMigrator`), and background parsing via `compute()`.
- **Screen lifecycle controller**: `SduiScreen` and `SduiController` handle loading, cached, refreshing, empty, and error states with `cacheKey`/header-scoped cache isolation, `patchNode` optimistic updates, and `SduiBindings` reactive `visible_if` evaluation.
- **Action dispatch and overlays**: Built-in actions (`navigate`, `open_url`, `show_snackbar`, `copy_to_clipboard`, `show_bottom_sheet`, `show_dialog`, `dismiss_bottom_sheet`) plus custom handlers, middleware, and debounce support.
- **Error isolation and inspection**: Per-node exception handling in `SduiRenderer`, subtree `SduiErrorBoundary`, and an opt-in long-press `SduiDebugOverlay` in debug builds.

## Installation

Add `sdui_core` to your `pubspec.yaml`:

```yaml
dependencies:
  sdui_core: ^0.4.0
```

Then fetch packages:

```sh
flutter pub get
```

Requires Dart `>=3.3.0 <4.0.0` and Flutter `>=3.22.0`.

## Quick start

```dart
import 'package:flutter/material.dart';
import 'package:sdui_core/sdui_core.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SduiCache.init();

  runApp(
    SduiScope(
      child: MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: SduiScreen(
              url: 'https://api.example.com/layouts/home',
            ),
          ),
        ),
      ),
    ),
  );
}
```

`SduiScope` provides default widget and action registries to descendant `SduiScreen` and `SduiWidget` widgets.

## JSON payload

Each node includes a registered `type`, a tree-unique `id`, an integer `version`, `props`, and `actions`:

```json
{
  "sdui_version": "1.0",
  "root": {
    "type": "sdui:column",
    "id": "home_column",
    "version": 1,
    "props": { "spacing": 12 },
    "actions": {},
    "children": [
      {
        "type": "sdui:text",
        "id": "headline",
        "version": 1,
        "props": { "text": "Welcome back", "style": "h2" },
        "actions": {}
      },
      {
        "type": "sdui:button",
        "id": "cta",
        "version": 1,
        "props": {
          "label": "Shop now",
          "variant": "filled",
          "visible_if": "props.showCta",
          "showCta": true
        },
        "actions": {
          "onTap": {
            "type": "navigate",
            "event": "open_catalog",
            "payload": { "route": "/catalog" }
          }
        }
      }
    ]
  }
}
```

## Custom widget registration

Create a `SduiWidgetRegistry`, register the built-in sets you need, add your custom builders, and pass the registry to `SduiScope`:

```dart
final registry = SduiWidgetRegistry()
  ..registerAll(createCoreWidgets())
  ..registerAll(createMaterialWidgets())
  ..register('myapp:promo_banner', (node, ctx) {
    final props = SduiProps(node.props);
    return Container(
      padding: props.getEdgeInsets('padding'),
      color: props.getColor('color', fallback: Colors.indigo),
      child: Text(props.getString('title')),
    );
  });

SduiScope(
  registry: registry,
  child: MaterialApp(
    home: Scaffold(
      body: SduiScreen(url: 'https://api.example.com/layouts/home'),
    ),
  ),
);
```

## Documentation and example

- [API documentation (pub.dev)](https://pub.dev/documentation/sdui_core/latest/)
- [Developer guide](doc/guide.md) — `SduiController`, `SduiBindings`, `SduiTheme`, custom transports, caching, and schemas
- [Built-in widgets and actions](doc/widgets-and-actions.md)
- [JSON Schemas](schema/v2.json) (`v1.json` and `v2.json`)
- [Example application](example/lib/main.dart)

## Running tests

```sh
flutter test
```

## Maintainer's Note

AI-assisted tools are part of my development workflow for `sdui_core`, from exploring implementation approaches to writing and refining code and tests. I use them to speed up iteration, but I make the architectural decisions, review the implementation, investigate failures, and take responsibility for what is released.

The project is built around a typed SDUI node model, schema validation and parsing, widget and action registries, and a controller that manages fetching, caching and screen state. The renderer translates the resulting node tree into native Flutter widgets.

This is an evolving codebase. I care about keeping the implementation understandable, the behavior verifiable, and the public API useful to other Flutter developers. Feedback, reproducible bug reports, and technically critical contributions are welcome.

## License

MIT — see [LICENSE](LICENSE).
