import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdui_core/sdui_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/mock_transport.dart';

// ---------------------------------------------------------------------------
// A realistic quick-commerce payload exercising the full feature surface.
// ---------------------------------------------------------------------------

Map<String, Object?> _ecommercePayload({
  bool showBanner = true,
  bool includeBroken = false,
}) =>
    {
      'sdui_version': '1.0',
      'root': <String, Object?>{
        'type': 'sdui:column',
        'id': 'home',
        'version': 1,
        'props': <String, Object?>{'spacing': 12, 'padding': 16},
        'actions': <String, Object?>{},
        'children': <Object?>[
          // Header row with cart badge (patched optimistically later).
          <String, Object?>{
            'type': 'sdui:row',
            'id': 'header',
            'version': 1,
            'props': <String, Object?>{'spacing': 8},
            'actions': <String, Object?>{},
            'children': <Object?>[
              <String, Object?>{
                'type': 'sdui:text',
                'id': 'greeting',
                'version': 1,
                'props': <String, Object?>{
                  'text': 'Hello, Shoppers',
                  'style': 'h2',
                },
                'actions': <String, Object?>{},
              },
              <String, Object?>{
                'type': 'sdui:text',
                'id': 'cart_badge',
                'version': 1,
                'props': <String, Object?>{'text': 'Cart: 0'},
                'actions': <String, Object?>{},
              },
            ],
          },

          // Promotional banner — hidden when showBanner prop is false.
          <String, Object?>{
            'type': 'sdui:text',
            'id': 'promo',
            'version': 1,
            'props': <String, Object?>{
              'text': 'SUMMER SALE — 20% OFF',
              'style': 'promo',
              'visible_if': 'props.showBanner',
              'showBanner': showBanner,
            },
            'actions': <String, Object?>{},
          },

          // Premium-only text gated by a live binding.
          <String, Object?>{
            'type': 'sdui:text',
            'id': 'premium_perks',
            'version': 1,
            'props': <String, Object?>{
              'text': 'Free express shipping unlocked',
              'visible_if': 'binding.user.isPremium',
            },
            'actions': <String, Object?>{},
          },

          // Product grid.
          <String, Object?>{
            'type': 'sdui:grid',
            'id': 'products',
            'version': 1,
            'props': <String, Object?>{'columns': 2, 'spacing': 8},
            'actions': <String, Object?>{},
            'children': <Object?>[
              _productCard('sku_1', 'Wireless Earbuds', '\$49'),
              _productCard('sku_2', 'Smart Watch', '\$129'),
            ],
          },

          // Add-to-cart button with a custom dispatched action.
          <String, Object?>{
            'type': 'sdui:button',
            'id': 'add_to_cart_btn',
            'version': 1,
            'props': <String, Object?>{
              'label': 'Add Earbuds to Cart',
              'variant': 'filled',
            },
            'actions': <String, Object?>{
              'onTap': <String, Object?>{
                'type': 'dispatch',
                'event': 'add_to_cart',
                'payload': <String, Object?>{'sku': 'sku_1'},
                'debounceMs': 300,
              },
            },
          },

          // Snackbar trigger (built-in action type).
          <String, Object?>{
            'type': 'sdui:button',
            'id': 'share_btn',
            'version': 1,
            'props': <String, Object?>{
              'label': 'Share deals',
              'variant': 'outlined',
            },
            'actions': <String, Object?>{
              'onTap': <String, Object?>{
                'type': 'show_snackbar',
                'event': 'share_deals',
                'payload': <String, Object?>{
                  'message': 'Deal link copied!',
                },
              },
            },
          },

          // Form input to exercise createFormWidgets.
          <String, Object?>{
            'type': 'sdui:text_field',
            'id': 'promo_code',
            'version': 1,
            'props': <String, Object?>{
              'label': 'Promo code',
              'hint': 'Enter SAVE20',
            },
            'actions': <String, Object?>{},
          },
          if (includeBroken)
            // A node whose builder will throw — exercises error isolation.
            <String, Object?>{
              'type': 'sdui:broken',
              'id': 'broken_node',
              'version': 1,
              'props': <String, Object?>{'message': 'boom'},
              'actions': <String, Object?>{},
            },
        ],
      },
    };

Map<String, Object?> _productCard(String sku, String title, String price) => {
      'type': 'sdui:column',
      'id': 'card_$sku',
      'version': 1,
      'props': <String, Object?>{'spacing': 4},
      'actions': <String, Object?>{},
      'children': <Object?>[
        {
          'type': 'sdui:text',
          'id': 'title_$sku',
          'version': 1,
          'props': {'text': title},
          'actions': {},
        },
        {
          'type': 'sdui:text',
          'id': 'price_$sku',
          'version': 1,
          'props': {'text': price, 'style': 'price'},
          'actions': {},
        },
        {
          'type': 'sdui:button',
          'id': 'buy_$sku',
          'version': 1,
          'props': {'label': 'Buy', 'variant': 'tonal'},
          'actions': {
            'onTap': {
              'type': 'dispatch',
              'event': 'buy_now',
              'payload': {'sku': sku},
            },
          },
        },
      ],
    };

Widget _brokenBuilder(SduiNode node, SduiBuildContext ctx) {
  throw Exception(node.props['message'] as String? ?? 'builder crash');
}

/// Slow transport that counts fetches — used to verify SWR cache behaviour.
final class _CountingSlowTransport implements SduiTransport {
  _CountingSlowTransport({
    required this.delay,
    required Map<String, Object?> payload,
    required this.onFetch,
  }) : _payload = payload;

  final Duration delay;
  final Map<String, Object?> _payload;
  final void Function() onFetch;

  @override
  Future<Map<String, Object?>> fetch(
    String url, {
    Map<String, String>? headers,
  }) async {
    onFetch();
    await Future<void>.delayed(delay);
    return _payload;
  }

  @override
  Future<void> dispose() async {}
}

/// Suppresses FlutterError reports matching [pattern] so intentional
/// builder crashes don't fail the test binding. Restores on teardown.
void _ignoreReportedErrorsMatching(WidgetTester tester, Pattern pattern) {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains(pattern)) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

/// Scrolls [finder] into view inside the first [Scrollable] and taps it.
Future<void> _scrollAndTap(
  WidgetTester tester,
  Finder finder,
) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

/// Builds the full app shell used across the use-case scenarios.
Future<SduiBindingsNotifier> _pumpApp(
  WidgetTester tester, {
  required SduiTransport transport,
  required SduiActionRegistry actionRegistry,
  SduiBindingsNotifier? bindings,
  VoidCallback? onLoad,
  void Function(SduiException)? onError,
  void Function(String, Map<String, Object?>)? onEvent,
  String cacheKey = 'user_1',
  bool enableCache = false,
  SduiController? controller,
}) async {
  final registry = SduiWidgetRegistry.withDefaults()
    ..register('sdui:broken', _brokenBuilder);

  final effectiveBindings = bindings ?? SduiBindingsNotifier();

  Widget body;
  if (controller != null) {
    body = SduiScreen.controlled(
      controller: controller,
      onEvent: onEvent,
      loadingBuilder: (_) => const Center(child: Text('LOADING')),
      errorBuilder: (_, err) => Center(child: Text('ERROR: ${err.code}')),
    );
  } else {
    body = SduiScreen(
      url: 'https://api.example.com/layouts/home',
      transport: transport,
      cacheKey: cacheKey,
      enableCache: enableCache,
      parseInIsolate: false,
      onLoad: onLoad,
      onError: onError,
      onEvent: onEvent,
      loadingBuilder: (_) => const Center(child: Text('LOADING')),
      errorBuilder: (_, err) => Center(child: Text('ERROR: ${err.code}')),
      emptyBuilder: (_) => const Center(child: Text('EMPTY')),
    );
  }

  await tester.pumpWidget(
    SduiBindings(
      notifier: effectiveBindings,
      child: SduiScope(
        registry: registry,
        actionRegistry: actionRegistry,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: body),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return effectiveBindings;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Complete use case — quick-commerce home screen', () {
    testWidgets(
        'fetch → validate → parse → render core+material+form+custom widgets',
        (tester) async {
      final transport = MockSduiTransport(_ecommercePayload());
      var loaded = false;

      await _pumpApp(
        tester,
        transport: transport,
        actionRegistry: SduiActionRegistry(),
        onLoad: () => loaded = true,
      );

      // Lifecycle callback fired.
      expect(loaded, isTrue);
      expect(transport.fetchCallCount, 1);

      // Header + grid products rendered.
      expect(find.text('Hello, Shoppers'), findsOneWidget);
      expect(find.text('Cart: 0'), findsOneWidget);
      expect(find.text('Wireless Earbuds'), findsOneWidget);
      expect(find.text('Smart Watch'), findsOneWidget);
      expect(find.text('\$49'), findsOneWidget);
      expect(find.text('\$129'), findsOneWidget);

      // Promo banner visible (showBanner=true in props).
      expect(find.text('SUMMER SALE — 20% OFF'), findsOneWidget);

      // Premium text hidden — binding.user.isPremium not set yet.
      expect(find.text('Free express shipping unlocked'), findsNothing);

      // Buttons rendered.
      expect(find.text('Add Earbuds to Cart'), findsOneWidget);
      expect(find.text('Share deals'), findsOneWidget);

      // Form widget rendered.
      expect(find.text('Promo code'), findsOneWidget);
    });

    testWidgets('custom action dispatch (add_to_cart) with payload + debounce',
        (tester) async {
      final handled = <Map<String, Object?>>[];
      final actionRegistry = SduiActionRegistry()
        ..register('add_to_cart', (action, ctx) async {
          handled.add(action.payload);
          return const SduiActionResult.success();
        });

      await _pumpApp(
        tester,
        transport: MockSduiTransport(_ecommercePayload()),
        actionRegistry: actionRegistry,
      );

      await _scrollAndTap(tester, find.text('Add Earbuds to Cart'));

      expect(handled, hasLength(1));
      expect(handled.first['sku'], 'sku_1');
    });

    testWidgets('built-in show_snackbar action displays message',
        (tester) async {
      await _pumpApp(
        tester,
        transport: MockSduiTransport(_ecommercePayload()),
        actionRegistry: SduiActionRegistry(),
      );

      await _scrollAndTap(tester, find.text('Share deals'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Deal link copied!'), findsOneWidget);
    });

    testWidgets('onEvent intercepts every dispatched event for analytics',
        (tester) async {
      final events = <String>[];
      final actionRegistry = SduiActionRegistry()
        ..register(
          'buy_now',
          (action, ctx) async => const SduiActionResult.success(),
        )
        ..register(
          'add_to_cart',
          (action, ctx) async => const SduiActionResult.success(),
        );

      await _pumpApp(
        tester,
        transport: MockSduiTransport(_ecommercePayload()),
        actionRegistry: actionRegistry,
        onEvent: (event, payload) => events.add(event),
      );

      await _scrollAndTap(tester, find.text('Buy').first);
      await _scrollAndTap(tester, find.text('Add Earbuds to Cart'));

      expect(events, containsAll(['buy_now', 'add_to_cart']));
    });

    testWidgets('binding-driven visible_if toggles without refetch',
        (tester) async {
      final transport = MockSduiTransport(_ecommercePayload());
      final actionRegistry = SduiActionRegistry();

      final bindings = await _pumpApp(
        tester,
        transport: transport,
        actionRegistry: actionRegistry,
      );

      // Initially hidden.
      expect(find.text('Free express shipping unlocked'), findsNothing);

      // Flip the binding — node becomes visible with no network call.
      bindings.put('user.isPremium', true);
      await tester.pumpAndSettle();

      expect(find.text('Free express shipping unlocked'), findsOneWidget);
      expect(transport.fetchCallCount, 1); // still only the initial fetch

      // Flip back — hidden again.
      bindings.put('user.isPremium', false);
      await tester.pumpAndSettle();

      expect(find.text('Free express shipping unlocked'), findsNothing);
    });

    testWidgets('props-driven visible_if evaluates node props', (tester) async {
      final transport = MockSduiTransport(_ecommercePayload(showBanner: false));

      await _pumpApp(
        tester,
        transport: transport,
        actionRegistry: SduiActionRegistry(),
      );

      expect(find.text('SUMMER SALE — 20% OFF'), findsNothing);
      expect(find.text('Hello, Shoppers'), findsOneWidget);
    });

    testWidgets(
        'patchNode applies optimistic prop override and clearPatch restores',
        (tester) async {
      final controller = SduiController(
        url: 'https://api.example.com/layouts/home',
        transport: MockSduiTransport(_ecommercePayload()),
        enableCache: false,
        parseInIsolate: false,
      );
      addTearDown(controller.dispose);

      await _pumpApp(
        tester,
        transport: MockSduiTransport(_ecommercePayload()),
        actionRegistry: SduiActionRegistry(),
        controller: controller,
      );

      expect(find.text('Cart: 0'), findsOneWidget);

      // Optimistic update — no network round trip.
      controller.patchNode('cart_badge', {'text': 'Cart: 3'});
      await tester.pumpAndSettle();

      expect(find.text('Cart: 3'), findsOneWidget);
      expect(find.text('Cart: 0'), findsNothing);

      // Clear restores server-provided props.
      controller.clearPatch('cart_badge');
      await tester.pumpAndSettle();

      expect(find.text('Cart: 0'), findsOneWidget);
    });

    testWidgets('controlled SduiScreen with external SduiController',
        (tester) async {
      final controller = SduiController(
        url: 'https://api.example.com/layouts/home',
        transport: MockSduiTransport(_ecommercePayload()),
        enableCache: false,
        parseInIsolate: false,
      );
      addTearDown(controller.dispose);

      await _pumpApp(
        tester,
        transport: MockSduiTransport(_ecommercePayload()),
        actionRegistry: SduiActionRegistry(),
        controller: controller,
      );

      expect(controller.state, SduiScreenState.success);
      expect(find.text('Hello, Shoppers'), findsOneWidget);

      // refresh() re-fetches through the same transport.
      await controller.refresh();
      await tester.pumpAndSettle();

      expect(find.text('Hello, Shoppers'), findsOneWidget);
    });

    testWidgets('error transport → error state shows errorBuilder with code',
        (tester) async {
      var sawError = false;

      await _pumpApp(
        tester,
        transport: ErrorTransport(),
        actionRegistry: SduiActionRegistry(),
        onError: (_) => sawError = true,
      );

      expect(sawError, isTrue);
      expect(find.textContaining('ERROR: SDUI_003'), findsOneWidget);
    });

    testWidgets('empty root → emptyBuilder is shown', (tester) async {
      final emptyPayload = <String, Object?>{
        'sdui_version': '1.0',
        'root': <String, Object?>{
          'type': 'sdui:column',
          'id': 'empty_root',
          'version': 1,
          'props': <String, Object?>{},
          'actions': <String, Object?>{},
          'children': <Object?>[],
        },
      };

      await _pumpApp(
        tester,
        transport: MockSduiTransport(emptyPayload),
        actionRegistry: SduiActionRegistry(),
      );

      expect(find.text('EMPTY'), findsOneWidget);
    });

    testWidgets('network failure surfaces SDUI_003 via onError',
        (tester) async {
      final transport = FailThenSucceedTransport(
        failCount: 1,
        payload: _ecommercePayload(),
      );
      final errors = <SduiException>[];

      await _pumpApp(
        tester,
        transport: transport,
        actionRegistry: SduiActionRegistry(),
        onError: errors.add,
      );

      expect(errors, hasLength(1));
      expect(errors.first.code, 'SDUI_003');
      expect(find.textContaining('ERROR: SDUI_003'), findsOneWidget);
      expect(transport.attempts, 1);
    });

    testWidgets('cache serves stale payload while refresh runs (SWR)',
        (tester) async {
      await SduiCache.init();
      await SduiCache.instance.set(
        'https://api.example.com/layouts/home',
        _ecommercePayload(),
        cacheKey: 'user_1',
      );
      addTearDown(SduiCache.instance.clear);

      var fetchCount = 0;
      final slowTransport = _CountingSlowTransport(
        delay: const Duration(milliseconds: 50),
        payload: _ecommercePayload(),
        onFetch: () => fetchCount++,
      );

      await _pumpApp(
        tester,
        transport: slowTransport,
        actionRegistry: SduiActionRegistry(),
        enableCache: true,
      );

      // Cache-first: content rendered immediately from cache.
      expect(find.text('Hello, Shoppers'), findsOneWidget);
      expect(fetchCount, 1);
    });

    testWidgets('cacheKey isolates entries per user', (tester) async {
      await SduiCache.init();
      addTearDown(SduiCache.instance.clear);

      // User A has a cached layout.
      await SduiCache.instance.set(
        'https://api.example.com/layouts/home',
        _ecommercePayload(),
        cacheKey: 'user_A',
      );

      // User B should NOT see user A's cache — falls through to network.
      final transportForB = MockSduiTransport(_ecommercePayload());
      await _pumpApp(
        tester,
        transport: transportForB,
        actionRegistry: SduiActionRegistry(),
        enableCache: true,
        cacheKey: 'user_B',
      );

      expect(transportForB.fetchCallCount, 1); // network hit for user B
    });

    testWidgets('SduiSchemaMigrator upgrades v1 payload before parse',
        (tester) async {
      final v1Payload = _ecommercePayload();
      final migrated = SduiSchemaMigrator.migrate(v1Payload);

      expect(migrated['sdui_version'], '2.0');

      final node = SduiParser.parse(migrated);
      expect(node, isNotNull);

      await _pumpApp(
        tester,
        transport: MockSduiTransport(migrated),
        actionRegistry: SduiActionRegistry(),
      );

      expect(find.text('Hello, Shoppers'), findsOneWidget);
    });

    testWidgets('SduiValidator rejects malformed payload with typed exception',
        (tester) async {
      final badPayload = <String, Object?>{
        'sdui_version': '1.0',
        'root': <String, Object?>{
          // Missing required 'type' → validation failure.
          'id': 'bad',
          'version': 1,
          'props': <String, Object?>{},
          'actions': <String, Object?>{},
        },
      };

      await _pumpApp(
        tester,
        transport: MockSduiTransport(badPayload),
        actionRegistry: SduiActionRegistry(),
      );

      // Parser throws SduiParseException carrying the validator's code.
      expect(find.textContaining('ERROR: MISSING_TYPE'), findsOneWidget);
    });

    testWidgets('middleware runs before custom action handler', (tester) async {
      final log = <String>[];
      final actionRegistry = SduiActionRegistry()
        ..addMiddleware((action, ctx, next) async {
          log.add('middleware:${action.event}');
          return next();
        })
        ..register('buy_now', (action, ctx) async {
          log.add('handler:${action.payload['sku']}');
          return const SduiActionResult.success();
        });

      await _pumpApp(
        tester,
        transport: MockSduiTransport(_ecommercePayload()),
        actionRegistry: actionRegistry,
      );

      await _scrollAndTap(tester, find.text('Buy').first);

      expect(log, ['middleware:buy_now', 'handler:sku_1']);
    });

    testWidgets('throwing builder is isolated — siblings still render',
        (tester) async {
      // Renderer intentionally reports builder crashes in debug mode.
      _ignoreReportedErrorsMatching(tester, 'boom');

      await _pumpApp(
        tester,
        transport: MockSduiTransport(_ecommercePayload(includeBroken: true)),
        actionRegistry: SduiActionRegistry(),
      );

      // Broken node did not crash the screen — siblings intact.
      expect(find.text('Hello, Shoppers'), findsOneWidget);
      expect(find.text('Add Earbuds to Cart'), findsOneWidget);
      expect(find.text('Promo code'), findsOneWidget);
      // Broken node did not render its message as a normal text.
      expect(find.text('boom'), findsNothing);
      // The renderer error tile is shown in place of the broken node.
      expect(find.textContaining('SDUI render error'), findsOneWidget);
    });

    testWidgets('SduiWidget renders a pre-parsed node directly (no network)',
        (tester) async {
      final node = SduiParser.parse(_ecommercePayload());

      await tester.pumpWidget(
        MaterialApp(
          home: SduiScope(
            registry: SduiWidgetRegistry.withDefaults(),
            actionRegistry: SduiActionRegistry(),
            child: Scaffold(
              body: SingleChildScrollView(child: SduiWidget(node: node)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hello, Shoppers'), findsOneWidget);
      expect(find.text('Wireless Earbuds'), findsOneWidget);
    });

    testWidgets('full lifecycle: loading → success, then refresh → success',
        (tester) async {
      final states = <SduiScreenState>[];
      final controller = SduiController(
        url: 'https://api.example.com/layouts/home',
        transport: MockSduiTransport(_ecommercePayload()),
        enableCache: false,
        parseInIsolate: false,
      );
      addTearDown(controller.dispose);

      // Initial state before any load.
      expect(controller.state, SduiScreenState.loading);

      controller.addListener(() => states.add(controller.state));

      await _pumpApp(
        tester,
        transport: MockSduiTransport(_ecommercePayload()),
        actionRegistry: SduiActionRegistry(),
        controller: controller,
      );

      expect(states, contains(SduiScreenState.success));
      expect(controller.state, SduiScreenState.success);

      await controller.refresh();
      await tester.pumpAndSettle();

      expect(states, contains(SduiScreenState.refreshing));
      expect(controller.state, SduiScreenState.success);
    });

    testWidgets('SduiProps type-safe accessors work on rendered nodes',
        (tester) async {
      final node = SduiParser.parse({
        'sdui_version': '1.0',
        'root': {
          'type': 'sdui:text',
          'id': 't1',
          'version': 1,
          'props': {
            'text': 'Props check',
            'style': 'h2',
            'maxLines': 2,
            'color': '#FF5722',
          },
          'actions': {},
        },
      });

      final props = SduiProps(node.props);
      expect(props.getString('text'), 'Props check');
      expect(props.getString('style'), 'h2');
      expect(props.getInt('maxLines'), 2);
      expect(props.getColor('color'), isNotNull);

      await tester.pumpWidget(
        MaterialApp(
          home: SduiScope(
            registry: SduiWidgetRegistry.withDefaults(),
            child: Scaffold(body: SduiWidget(node: node)),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Props check'), findsOneWidget);
    });
  });
}
