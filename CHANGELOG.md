# Changelog

All notable changes to `sdui_core` are documented here.

## 0.4.0

### Breaking changes
- Removed unfinished WebSocket transport, diffing, template resolution, animations, and CLI APIs.
- Removed `scrollController` and `physics` parameters from `SduiScreen`.

### Changed
- Added `cacheKey` support and automatic header-based cache isolation.
- `SduiScreen` now reloads when headers or `cacheKey` change.
- Clarified that `refresh` actions require a registered handler; they do not automatically call `SduiController.refresh()`.

### Fixed
- Overlay actions now respect middleware and debounce configuration.
- Prevented stale responses from overwriting newer results during concurrent refreshes.
- Fixed debounce handling so failed actions can be retried immediately.

## 0.3.2

### Added
- Added nine form widgets, including text fields, checkboxes, radio buttons, sliders, switches, and dropdowns.
- Added JSON-defined error boundaries with `SduiErrorBoundary`.
- Added JSON Schema v2 support and schema migration from v1.
- Added node-level error isolation during widget rendering.

## 0.3.1

### Added
- Added default Material, Cupertino, and core widget registration through `SduiScope`.
- Added modal overlay support for dialogs and bottom sheets.

## 0.3.0

### Added
- Introduced `SduiController` and `SduiScreen.controlled()` for external state management.
- Added optimistic UI updates through `patchNode()` and patch clearing APIs.
- Added reactive bindings with `SduiBindings` and `SduiBindingsNotifier`.
- Added binding-based conditional rendering through `visible_if`.
- Added configurable navigation through `navigatorKey`.

## 0.2.3

### Changed
- Improved background JSON parsing using Flutter's `compute()`.

## 0.2.2

### Changed
- Replaced `cached_network_image` with Flutter's built-in `Image.network`, removing the additional dependency.

## 0.2.0

### Breaking changes
- Reworked registry initialization to use explicitly configured widget and action registries.
- Renamed `SduiParser.parseAsync()` to `SduiParser.parseString()`.
- Updated `SduiWidgetRegistry.resolve()` to require `nodePath`.

### Added
- Introduced HTTP transport and configurable network requests.
- Added caching, validation, and structured exceptions.
- Added JSON parsing and typed SDUI node trees.
- Added conditional rendering, theming, and debugging utilities.
- Added action middleware, event interception, and debouncing.
- Expanded core, Material, and Cupertino widget builders.

## 0.1.0

### Initial release
- Introduced JSON-based server-driven UI rendering with native Flutter widgets.
- Added JSON parsing, widget registries, and action handling.
- Added core layout, display, and interaction widgets.
- Added built-in navigation, snackbar, clipboard, and dispatch actions.
- Added configurable screen refresh and error handling.
