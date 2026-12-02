# Developer Guide

This guide covers the core APIs and configuration options in `sdui_core`.

## Lifecycle and `SduiController`

`SduiScreen` manages a 7-state lifecycle (`SduiScreenState`):

| State | Meaning |
|---|---|
| `loading` | Initial load with no cached payload |
| `loadingWithCache` | Stale cached payload rendered while a fetch runs |
| `success` | Fresh payload parsed and rendered |
| `refreshing` | Re-fetching while existing content stays visible |
| `error` | Fetch or parse failed with no cached fallback |
| `errorWithCache` | Fetch failed while cached content remains visible with a banner |
| `empty` | Parsed root is an `SduiParentNode` with no children |

For external state management (e.g. `bloc`, `provider`, `riverpod`), construct an `SduiController` and pass it to `SduiScreen.controlled`:

```dart
final controller = SduiController(
  url: 'https://api.example.com/layouts/home',
  headers: {'Authorization': 'Bearer $token'},
  cacheKey: userId,
  enableCache: true,
  refreshInterval: const Duration(minutes: 10),
);

SduiScreen.controlled(controller: controller);
```

`SduiController` also supports optimistic local prop overrides without a network request:

```dart
controller.patchNode('cart_badge', {'text': '3'});
controller.clearPatch('cart_badge');
controller.clearAllPatches();
await controller.refresh();
```

## Conditional visibility and `SduiBindings`

`SduiRenderer` evaluates `props['visible_if']` before invoking a node builder:

- Absent or `null`: visible.
- `bool`: used directly.
- `"props.<key>"`: resolves `node.props[key]` (`null` or `'false'` hides the node).
- `"binding.<key>"`: resolves from the nearest `SduiBindings` ancestor.
- Any other non-empty string (except `'false'`): visible.

To update visibility reactively from client state, wrap `SduiScope` with `SduiBindings`:

```dart
final bindings = SduiBindingsNotifier({
  'user.isPremium': false,
});

SduiBindings(
  notifier: bindings,
  child: SduiScope(
    child: MaterialApp(
      home: Scaffold(
        body: SduiScreen(url: 'https://api.example.com/layouts/home'),
      ),
    ),
  ),
);

// Update later without re-fetching JSON:
bindings.put('user.isPremium', true);
```

## Action registry, middleware, and `navigatorKey`

Register custom action handlers and middleware on an `SduiActionRegistry`:

```dart
final actionRegistry = SduiActionRegistry()
  ..addMiddleware((action, ctx, next) async {
    debugPrint('Action: ${action.event}');
    return next();
  })
  ..register('add_to_cart', (action, ctx) async {
    final sku = action.payload['sku'] as String?;
    return SduiActionResult.success(data: sku);
  });
```

Built-in action types (`navigate`, `open_url`, `copy_to_clipboard`, `show_snackbar`, `dismiss_bottom_sheet`) are handled directly by `SduiActionRegistry` before custom handlers. To route a custom navigation handler (such as `go_router`), use `"type": "dispatch"` with a custom `"event"` name in JSON.

Pass a `GlobalKey<NavigatorState>` to both `SduiScope` and `MaterialApp` so `SduiActionContext.navigator` remains valid across `await` boundaries:

```dart
final navigatorKey = GlobalKey<NavigatorState>();

SduiScope(
  navigatorKey: navigatorKey,
  actionRegistry: actionRegistry,
  child: MaterialApp(
    navigatorKey: navigatorKey,
    home: const Scaffold(
      body: SduiScreen(url: 'https://api.example.com/layouts/home'),
    ),
  ),
);
```

## Theming with `SduiTheme`

Wrap your tree in `SduiTheme` to map named `style` values in `sdui:text` nodes to custom `TextStyle`s before falling back to Material's `TextTheme`:

```dart
SduiTheme(
  styles: const {
    'promo': TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
    'fine_print': TextStyle(fontSize: 11, color: Colors.grey),
  },
  child: SduiScope(
    child: MaterialApp(home: ...),
  ),
);
```

## Transports and caching

`SduiScreen` defaults to `HttpSduiTransport`, which supports configurable `timeout`, `retryCount`, and `retryDelay` exponential back-off. Implement `SduiTransport` to integrate custom HTTP clients such as `dio`:

```dart
abstract interface class SduiTransport {
  Future<Map<String, Object?>> fetch(String url, {Map<String, String>? headers});
  Future<void> dispose();
}
```

`SduiCache` persists fetched JSON maps in `SharedPreferences`. Initialize it with `await SduiCache.init()` before calling `runApp`.

Cache entries are isolated by `url` plus scope:
- When `cacheKey` is supplied on `SduiScreen` or `SduiController` (for example a user or tenant ID), entries are scoped to `url` + `cacheKey` so rotating auth tokens for the same user still hit the cache while different accounts stay isolated.
- When `cacheKey` is omitted and `headers` is non-empty, `SduiCache` automatically isolates entries using a canonical digest of the request headers.

## Validation, migration, and schemas

`SduiParser.parse(map)` validates the full tree (`SduiValidator`) and constructs an immutable `SduiNode` tree. Use `SduiParser.parseString(jsonString)` to decode and parse via Flutter's `compute()`.

- **Schema v1.0 and v2.0**: JSON Schemas are provided in [schema/v1.json](../schema/v1.json) and [schema/v2.json](../schema/v2.json). Schema `2.0` adds optional root `metadata` and requires `version` on every node (`MISSING_NODE_VERSION`).
- **Migration**: `SduiSchemaMigrator.migrate(payload)` returns a non-mutating v2.0 copy of a v1.0 payload.

## Error handling and debugging

- **Per-node builder protection**: `SduiRenderer` catches exceptions thrown inside widget builders, rendering an inline error tile in debug mode and `SizedBox.shrink()` in release mode.
- **Subtree error boundary**: Wrap risky subtrees in `SduiErrorBoundary(node: node, onError: (error, stack) { ... }, child: ...)` or use `"type": "sdui:error_boundary"` in JSON.
- **Debug inspector**: Enable `SduiDebugOverlay.enabled = true` in debug builds to inspect a node's `id`, `type`, `version`, tree path, prop count, and action count on long-press.
- **Logging**: Control debug logs with `SduiLogger.enabled` and `SduiLogger.tag` (no-op in release builds).

### Exception codes

| Code | Exception | Meaning |
|---|---|---|
| `SDUI_001` | `SduiParseException` | JSON payload or node structure is invalid |
| `SDUI_002` | `SduiVersionException` | `sdui_version` is missing or unsupported |
| `SDUI_003` | `SduiNetworkException` | Network or HTTP failure |
| `SDUI_004` | `SduiUnknownWidgetException` | Unregistered widget type with no fallback |
| `SDUI_005` | `SduiActionException` | Unhandled custom action event |
| `SDUI_006` | `SduiCacheException` | Cache read or write failure |
