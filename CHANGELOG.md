# Changelog

All notable changes to `sdui_core` are documented here.

## 0.4.0

### Breaking changes
- Removed unfinished `WebSocketSduiTransport` (`ws_transport.dart`), `SduiTransport.subscribe()`, and the `web_socket_channel` dependency.
- Removed unused `SduiDiffer` (`sdui_differ.dart`) and associated diff tests/benchmarks.
- Removed unfinished `SduiTemplateResolver` (`sdui_template.dart`), `SduiAnimations` (`sdui_animations.dart`), and the `sdui` CLI (`bin/sdui.dart`, `lib/src/cli/`).
- Removed unused `scrollController` and `physics` parameters from `SduiScreen`.

### Changed
- Added `cacheKey` and automatic header-scoped cache key isolation to `SduiCache`, `SduiController`, and `SduiScreen`.
- Updated `SduiScreen.didUpdateWidget` to reload when `headers` or `cacheKey` change.
- Updated `README.md` and added documentation in `doc/guide.md` and `doc/widgets-and-actions.md`.
- Documented debounce semantics, `refresh` action wiring (handler-defined), and overlay/middleware interaction in `doc/widgets-and-actions.md`.

### Fixed
- Overlay actions (`show_bottom_sheet`, `show_dialog`) now run through the action middleware chain and honour `debounceMs` instead of short-circuiting before both.
- Concurrent `SduiController` fetches no longer race: a slower (stale) response can no longer overwrite a newer one — out-of-order responses are dropped via a fetch generation guard.
- A failed action handler now rolls back the debounce window so an immediate retry is not swallowed; failed attempts previously consumed the window and reported success on retry.
- Corrected the `refresh` action comment: it is **not** auto-wired to `SduiController.refresh()`; register a handler for `action.event` or call `controller.refresh()` yourself.

## 0.3.2

### Added
- Added nine form widget builders through `createFormWidgets()`, registered automatically by `SduiScope`:
  - `sdui:text_field`
  - `sdui:checkbox`
  - `sdui:checkbox_list_tile`
  - `sdui:radio`
  - `sdui:radio_list_tile`
  - `sdui:slider`
  - `sdui:range_slider`
  - `sdui:switch`
  - `sdui:dropdown`
- Added `SduiErrorBoundary`, which catches Flutter build errors within its subtree and supports an `onError` callback.
- Added `sdui:error_boundary` for declaring error boundaries in JSON.
- Added JSON Schema draft-07 definitions in `schema/v1.json` and `schema/v2.json`.
- Added `SduiSchemaMigrator.migrate()` for non-mutating, idempotent v1-to-v2 migration.

### Changed
- Added support for `sdui_version: "2.0"` in the parser and validator.
- Version 2 payloads require an explicit `version` on every node.
- Root-level `metadata` is optional.
- Renderer builder exceptions are handled at the individual node level; in debug mode an error tile is displayed, and in release mode the affected node collapses to `SizedBox.shrink()`.

## 0.3.1

### Fixed
- Added `SduiWidgetRegistry.configureDefaultFactory()` so `SduiScope` initializes default builders and merges them into `SduiWidgetRegistry.defaults`.
- Updated `SduiScope` default initialization to include core, Material, and Cupertino widget builders.
- Updated `sdui:bottom_sheet` and `sdui:dialog` to render inside Flutter modal overlays instead of inline.
- Added overlay callback wiring via `SduiActionRegistry.withOverlayCallback()`.
- Connected `show_bottom_sheet`, `show_dialog`, and `dismiss_bottom_sheet` actions to modal overlays and `Navigator.pop()`.

### Example
- Updated the example registry setup to use `SduiWidgetRegistry.withDefaults()`.

## 0.3.0

### Added
- **Controller API**:
  - Added `SduiController`, a `ChangeNotifier` for managing SDUI fetching, parsing, caching, and screen state.
  - Added `SduiScreen.controlled(controller:)` for supplying an externally managed controller.
  - Added `patchNode(nodeId, props)` for applying local property overrides.
  - Added `clearPatch()` and `clearAllPatches()` to remove overrides.
  - Added `refresh()` for programmatic reloads.
  - Exposed `effectiveNode` for observing the rendered node tree.
- **Reactive bindings**:
  - Added `SduiBindings` and `SduiBindingsNotifier` for injecting observable values into the SDUI tree.
  - Extended `visible_if` to support `binding.*` expressions alongside `props.*`.
- **Navigation**:
  - Added `navigatorKey` to `SduiScope` and exposed it through `SduiBuildContext` and `SduiActionContext`.
  - Updated built-in navigation actions to use the configured navigator key when available.

### Fixed
- Added mounted-context guards before accessing `Navigator` and `ScaffoldMessenger` in built-in action handlers.

## 0.2.3

### Changed
- Replaced `dart:isolate` / `Isolate.run()` in `SduiParser.parseString()` with Flutter's `compute()`.
- Updated README integration examples and documentation.

## 0.2.2

### Changed
- Replaced `cached_network_image` with Flutter's built-in `Image.network` in the `sdui:image` builder.
- Removed `cached_network_image` from package dependencies while keeping loading and error placeholder builders.

## 0.2.1

### Changed
- Updated package documentation and README presentation.

## 0.2.0

### Breaking changes
- Removed singleton accessors from `SduiWidgetRegistry` and `SduiActionRegistry`; registries are instantiated directly and supplied through `SduiScope`.
- Renamed `SduiParser.parseAsync` to `SduiParser.parseString`.
- Changed `SduiWidgetRegistry.resolve()` to require the named `nodePath` parameter.

### Added
- **Transport**: Added the `SduiTransport` interface, `HttpSduiTransport` (timeouts, headers, retry count, retry delay), and `WebSocketSduiTransport` (stream subscription and reconnection configuration).
- **Caching**: Added `SduiCache` backed by `shared_preferences` and added `SduiCacheException`.
- **Validation and parsing**: Added `SduiValidator`, structured validation error codes, and `SduiParser.validate()`.
- **Tree utilities**: Added `SduiDiffer` and `SduiProps`.
- **Rendering**: Added `SduiTheme`, `visible_if` conditional rendering, `SduiWidget`, and `SduiDebugOverlay`.
- **Screen state**: Added explicit `SduiScreenState` lifecycle states, `onLoad`/`onError`/`onEvent`/`onRefresh` callbacks, `pullToRefresh`, and `emptyBuilder`.
- **Actions**: Added `SduiActionRegistry.addMiddleware()`, `withEventInterceptor()`, and `SduiAction.debounceMs`.
- **Widget builders**: Added namespace wildcard resolution, `createMaterialWidgets()`, `createCupertinoWidgets()`, and additional core layout/display widgets.
- **Utilities**: Added `SduiLogger`, `SduiIcons`, `SduiColorParsing`, and `SduiContextExtension`.

## 0.1.0

### Initial release
- Added JSON-based server-driven UI rendering using native Flutter widgets.
- Added `SduiParser` for converting JSON payloads into typed `SduiNode` trees, including background parsing via isolates.
- Added `SduiKeyManager` for deterministic widget keys and `SduiScope` for providing widget and action registries.
- Added core widget builders for text, images, containers, layouts, buttons, icons, lists, grids, cards, and spacing/alignment helpers.
- Added built-in actions (`navigate`, `open_url`, `show_snackbar`, `copy_to_clipboard`, `dispatch`).
- Added sealed `SduiException` subtypes for parse, version, network, widget resolution, and action errors.
- Added configurable periodic refresh via `SduiScreen.refreshInterval`.
