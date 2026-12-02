import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdui_core/sdui_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/mock_transport.dart';
import '../helpers/test_helpers.dart';

final class _ScriptedTransport implements SduiTransport {
  _ScriptedTransport(this._onFetch);

  final Future<Map<String, Object?>> Function(
    String url,
    Map<String, String>? headers,
    int call,
  ) _onFetch;
  int _call = 0;

  @override
  Future<Map<String, Object?>> fetch(
    String url, {
    Map<String, String>? headers,
  }) =>
      _onFetch(url, headers, ++_call);

  @override
  Future<void> dispose() async {}
}

Map<String, Object?> _payload(String id) => {
      'sdui_version': '1.0',
      'root': <String, Object?>{
        'type': 'sdui:column',
        'id': id,
        'version': 1,
        'props': <String, Object?>{},
        'actions': <String, Object?>{},
        'children': <Object?>[],
      },
    };

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SduiCache.init();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SduiActionRegistry.defaults.clear();
  });

  group('Overlay actions with middleware and debounce', () {
    testWidgets(
        'middleware runs for both custom dispatch and show_bottom_sheet '
        'overlay', (tester) async {
      final registry = SduiActionRegistry();
      var middlewareSaw = 0;
      registry.addMiddleware((action, ctx, next) async {
        middlewareSaw++;
        return next();
      });
      registry.register(
        'custom',
        (a, c) async => const SduiActionResult.success(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final actx = SduiActionContext(
                flutterContext: ctx,
                nodeProps: const {},
                nodePath: 'root',
              );
              Future<void>(() async {
                await registry.dispatch(
                  'custom',
                  const SduiAction(
                    type: SduiActionType.dispatch,
                    event: 'custom',
                  ),
                  actx,
                );
                final wrapped = registry.withOverlayCallback(
                  (a, c) async => const SduiActionResult.success(),
                );
                await wrapped.dispatch(
                  'open_sheet',
                  const SduiAction(
                    type: SduiActionType.showBottomSheet,
                    event: 'open_sheet',
                  ),
                  actx,
                );
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        middlewareSaw,
        2,
        reason:
            'middleware must see both the custom action and the overlay action',
      );
    });

    testWidgets(
        'debounceMs applies to show_dialog — overlay callback fires once',
        (tester) async {
      final registry = SduiActionRegistry();
      var callbackCount = 0;
      final wrapped = registry.withOverlayCallback((a, c) async {
        callbackCount++;
        return const SduiActionResult.success();
      });
      const action = SduiAction(
        type: SduiActionType.showDialog,
        event: 'confirm',
        debounceMs: 60000,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final actx = SduiActionContext(
                flutterContext: ctx,
                nodeProps: const {},
                nodePath: 'root',
              );
              Future<void>(() async {
                await wrapped.dispatch('confirm', action, actx);
                await wrapped.dispatch('confirm', action, actx);
                await wrapped.dispatch('confirm', action, actx);
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        callbackCount,
        1,
        reason: 'debounceMs on overlay actions must be honoured',
      );
    });
  });

  group('SduiActionType.refresh dispatch', () {
    testWidgets(
        'runs user-registered handler for refresh action without auto-wiring',
        (tester) async {
      final registry = SduiActionRegistry();
      final controller = SduiController(
        url: 'https://api.test/home',
        transport: MockSduiTransport(_payload('home')),
        enableCache: false,
        parseInIsolate: false,
      );
      await controller.load();
      expect(controller.node, isNotNull);
      var wiredRefresh = 0;
      registry.register('reload', (a, c) async {
        wiredRefresh++;
        await controller.refresh();
        return const SduiActionResult.success();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final actx = SduiActionContext(
                flutterContext: ctx,
                nodeProps: const {},
                nodePath: 'root',
              );
              Future<void>(() async {
                final result = await registry.dispatch(
                  'reload',
                  const SduiAction(
                    type: SduiActionType.refresh,
                    event: 'reload',
                  ),
                  actx,
                );
                expect(result.isSuccess, isTrue);
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        wiredRefresh,
        1,
        reason: 'user-registered handler must run for refresh actions',
      );

      controller.dispose();
    });

    testWidgets('throws SduiActionException when no handler is registered',
        (tester) async {
      final registry = SduiActionRegistry();
      Object? caught;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final actx = SduiActionContext(
                flutterContext: ctx,
                nodeProps: const {},
                nodePath: 'root',
              );
              Future<void>(() async {
                try {
                  await registry.dispatch(
                    'reload',
                    const SduiAction(
                      type: SduiActionType.refresh,
                      event: 'reload',
                    ),
                    actx,
                  );
                } on SduiActionException catch (e) {
                  caught = e;
                }
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        caught,
        isA<SduiActionException>(),
        reason: 'unhandled refresh events throw SduiActionException',
      );
    });
  });

  group('Debounce semantics', () {
    testWidgets('debounced action returns success without running handler',
        (tester) async {
      final registry = SduiActionRegistry();
      var runs = 0;
      registry.register('save', (a, c) async {
        runs++;
        return const SduiActionResult.success();
      });
      const action = SduiAction(
        type: SduiActionType.dispatch,
        event: 'save',
        debounceMs: 60000,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final actx = SduiActionContext(
                flutterContext: ctx,
                nodeProps: const {},
                nodePath: 'root',
              );
              Future<void>(() async {
                final r1 = await registry.dispatch('save', action, actx);
                final r2 = await registry.dispatch('save', action, actx);
                expect(r1.isSuccess, isTrue);
                expect(
                  r2.isSuccess,
                  isTrue,
                  reason: 'debounced result still reports success',
                );
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(runs, 1, reason: 'second dispatch must be swallowed');
    });

    testWidgets(
        'debounce is keyed per event name — a second node with a shorter '
        "window is still swallowed by the first node's timestamp",
        (tester) async {
      final registry = SduiActionRegistry();
      var runs = 0;
      registry.register('submit', (a, c) async {
        runs++;
        return const SduiActionResult.success();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final actx = SduiActionContext(
                flutterContext: ctx,
                nodeProps: const {},
                nodePath: 'root',
              );
              Future<void>(() async {
                // Node A: 60s window — stamps the shared key.
                await registry.dispatch(
                  'submit',
                  const SduiAction(
                    type: SduiActionType.dispatch,
                    event: 'submit',
                    debounceMs: 60000,
                  ),
                  actx,
                );
                // Node B: 50s window (shorter than A). B never fired before,
                // so its own window should be open — but the shared
                // _lastFired['submit'] is measured from A's fire.
                await registry.dispatch(
                  'submit',
                  const SduiAction(
                    type: SduiActionType.dispatch,
                    event: 'submit',
                    debounceMs: 50000,
                  ),
                  actx,
                );
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        runs,
        1,
        reason:
            "shared _lastFired[eventName] applies the first call's timestamp "
            "to subsequent positive debounce windows for 'submit'",
      );
    });

    testWidgets(
        'debounceMs <= 0 bypasses debounce and does not swallow dispatches',
        (tester) async {
      final registry = SduiActionRegistry();
      var runs = 0;
      registry.register('submit', (a, c) async {
        runs++;
        return const SduiActionResult.success();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final actx = SduiActionContext(
                flutterContext: ctx,
                nodeProps: const {},
                nodePath: 'root',
              );
              Future<void>(() async {
                await registry.dispatch(
                  'submit',
                  const SduiAction(
                    type: SduiActionType.dispatch,
                    event: 'submit',
                    debounceMs: 60000,
                  ),
                  actx,
                );
                await registry.dispatch(
                  'submit',
                  const SduiAction(
                    type: SduiActionType.dispatch,
                    event: 'submit',
                    debounceMs: 0,
                  ),
                  actx,
                );
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(runs, 2);
    });

    testWidgets(
        'failed handler rolls back the debounce window so retry is allowed',
        (tester) async {
      final registry = SduiActionRegistry();
      var attempts = 0;
      registry.register('save', (a, c) async {
        attempts++;
        if (attempts == 1) {
          throw SduiActionException(actionName: 'save', message: 'boom');
        }
        return const SduiActionResult.success();
      });
      const action = SduiAction(
        type: SduiActionType.dispatch,
        event: 'save',
        debounceMs: 60000,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final actx = SduiActionContext(
                flutterContext: ctx,
                nodeProps: const {},
                nodePath: 'root',
              );
              Future<void>(() async {
                try {
                  await registry.dispatch('save', action, actx);
                  fail('expected throw');
                } on SduiActionException catch (_) {}
                final r = await registry.dispatch('save', action, actx);
                expect(r.isSuccess, isTrue);
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        attempts,
        2,
        reason:
            'a failed attempt must roll back the debounce timestamp so retry '
            'runs immediately',
      );
    });
  });

  group('onEvent interceptor ordering', () {
    testWidgets('onEvent fires before the debounce check', (tester) async {
      final registry = SduiActionRegistry();
      var handlerRuns = 0;
      registry.register('tap', (a, c) async {
        handlerRuns++;
        return const SduiActionResult.success();
      });
      final events = <String>[];
      final wrapped = registry.withEventInterceptor((e, p) => events.add(e));
      const action = SduiAction(
        type: SduiActionType.dispatch,
        event: 'tap',
        debounceMs: 60000,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final actx = SduiActionContext(
                flutterContext: ctx,
                nodeProps: const {},
                nodePath: 'root',
              );
              Future<void>(() async {
                await wrapped.dispatch('tap', action, actx);
                await wrapped.dispatch('tap', action, actx);
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        events,
        ['tap', 'tap'],
        reason: 'analytics sees 2 events while only 1 handler run occurred',
      );
      expect(handlerRuns, 1);
    });
  });

  group('Header-scoped cache isolation', () {
    test('different Authorization values map to distinct cache entries',
        () async {
      final cache = SduiCache.instance;
      const url = 'https://api.test/home';
      await cache.set(
        url,
        const {
          'root': {'id': 'user-a'},
        },
        headers: {'Authorization': 'Bearer A'},
      );
      await cache.set(
        url,
        const {
          'root': {'id': 'user-b'},
        },
        headers: {'Authorization': 'Bearer B'},
      );

      final a = await cache.get(url, headers: {'Authorization': 'Bearer A'});
      final b = await cache.get(url, headers: {'Authorization': 'Bearer B'});
      final none = await cache.get(url);

      expect(a?['root'], {'id': 'user-a'});
      expect(b?['root'], {'id': 'user-b'});
      expect(none, isNull, reason: 'unscoped read must not leak either entry');
    });

    test('header key order and case do not fragment the cache', () async {
      final cache = SduiCache.instance;
      const url = 'https://api.test/home2';
      await cache.set(
        url,
        const {
          'root': {'id': 'canonical'},
        },
        headers: {'X-Tenant': 't1', 'Authorization': 'Bearer A'},
      );
      final reordered = await cache.get(
        url,
        headers: {'authorization': 'Bearer A', 'x-tenant': 't1'},
      );
      expect(
        reordered?['root'],
        {'id': 'canonical'},
        reason: 'sorted lowercase digest must normalize order/case',
      );
    });

    test('cacheKey takes precedence over headers when both are provided',
        () async {
      final cache = SduiCache.instance;
      const url = 'https://api.test/home3';
      await cache.set(
        url,
        const {
          'root': {'id': 'by-key'},
        },
        cacheKey: 'user-1',
        headers: {'Authorization': 'Bearer A'},
      );
      final hit = await cache.get(
        url,
        cacheKey: 'user-1',
        headers: {'Authorization': 'Bearer B'},
      );
      expect(hit?['root'], {'id': 'by-key'});
    });
  });

  group('Wildcard resolution', () {
    testWidgets('exact match beats namespace wildcard', (tester) async {
      final registry = SduiWidgetRegistry()
        ..register(
          'myapp:button',
          (node, ctx) => const Text('EXACT'),
        )
        ..registerNamespaceWildcard(
          'myapp',
          (node, ctx) => const Text('WILDCARD'),
        );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              final sctx = testBuildContext(ctx, registry: registry);
              final exact = registry.resolve('myapp:button', nodePath: 'root');
              final wild = registry.resolve('myapp:card', nodePath: 'root');
              final exactW = exact(testLeaf(type: 'myapp:button'), sctx);
              final wildW = wild(testLeaf(type: 'myapp:card'), sctx);
              Future<void>(() async {
                expect((exactW as Text).data, 'EXACT');
                expect((wildW as Text).data, 'WILDCARD');
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('type without a namespace does not hit the wildcard',
        (tester) async {
      final registry = SduiWidgetRegistry()
        ..registerNamespaceWildcard(
          'myapp',
          (node, ctx) => const Text('WILDCARD'),
        );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              Future<void>(() async {
                expect(
                  () => registry.resolve('button', nodePath: 'root'),
                  throwsA(isA<SduiUnknownWidgetException>()),
                );
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    });
  });

  group('SduiController concurrent refresh and lifecycle guards', () {
    test(
        'slower (stale) response does not overwrite faster (fresh) one '
        'via fetch generation guard', () async {
      final transport = _ScriptedTransport((url, headers, call) async {
        if (call == 1) {
          return _payload('stale');
        }
        if (call == 2) {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return _payload('stale-late');
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return _payload('fresh');
      });
      final controller = SduiController(
        url: 'https://api.test/home',
        transport: transport,
        enableCache: false,
        parseInIsolate: false,
      );
      await controller.load();
      expect(controller.node!.id, 'stale');

      final f1 = controller.refresh();
      final f2 = controller.refresh();
      await Future.wait([f1, f2]);
      await Future<void>.delayed(const Duration(milliseconds: 120));

      final finalId = controller.node!.id;
      expect(
        finalId,
        'fresh',
        reason: 'out-of-order responses must be dropped via generation guard '
            '(actual: $finalId)',
      );

      controller.dispose();
    });

    test('no state flip and no notify after dispose mid-fetch', () async {
      final transport = _ScriptedTransport((url, headers, call) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return _payload('late');
      });
      final controller = SduiController(
        url: 'https://api.test/home',
        transport: transport,
        enableCache: false,
        parseInIsolate: false,
      );
      var notifiedAfterDispose = 0;
      var disposed = false;
      controller.addListener(() {
        if (disposed) notifiedAfterDispose++;
      });

      final future = controller.load();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      disposed = true;
      controller.dispose();
      await future;

      expect(
        controller.state,
        isNot(SduiScreenState.success),
        reason: 'disposed controller must not flip to success',
      );
      expect(notifiedAfterDispose, 0);
    });

    test('refreshInterval stops after dispose and skips disposed initial load',
        () async {
      var fetches = 0;
      final transport = _ScriptedTransport((url, headers, call) async {
        fetches++;
        await Future<void>.delayed(const Duration(milliseconds: 25));
        return _payload('x');
      });
      final controller = SduiController(
        url: 'https://api.test/home',
        transport: transport,
        enableCache: false,
        parseInIsolate: false,
        refreshInterval: const Duration(milliseconds: 30),
      );
      final initial = controller.load();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      controller.dispose();
      await initial;
      final afterDispose = fetches;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(
        fetches,
        afterDispose,
        reason: 'timer must not start or keep firing after dispose',
      );
    });
  });
}
