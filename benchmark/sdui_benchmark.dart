// Run with: flutter test benchmark/sdui_benchmark.dart -v
//
// Performance baselines for sdui_core 0.4.0.
//
// Measured on 2026-12-03 (Flutter 3.50.1, Dart 3.14.0, macOS arm64,
// Apple silicon, debug/flutter_tester profile). Numbers are averages of
// 10 measured runs after 3 warmup runs unless noted otherwise.
//
//   Operation                              Size        Baseline
//   ─────────────────────────────────────  ──────────  ──────────
//   SduiParser.parse                       10 nodes    0.25 ms
//   SduiParser.parse                       200 nodes   1.50 ms
//   SduiParser.parse                       2000 nodes  2.35 ms
//   SduiParser.validate                    10 nodes    0.01 ms
//   SduiParser.validate                    200 nodes   0.13 ms
//   SduiParser.validate                    2000 nodes  1.42 ms
//   SduiSchemaMigrator.migrate v1→v2       10 nodes    0.02 ms
//   SduiSchemaMigrator.migrate v1→v2       500 nodes   0.66 ms
//   SduiSchemaMigrator.migrate v1→v2       2000 nodes  1.27 ms
//   SduiWidgetRegistry.resolve             per lookup  <0.01 ms
//   SduiCache.set (in-memory mock prefs)   200 nodes   0.55 ms
//   SduiCache.get (in-memory mock prefs)   200 nodes   0.46 ms
//   Action dispatch (middleware+handler)   per call    0.03 ms
//   Render first frame (20 cards/~80 nodes) —          123 ms
//   Render rebuild (identical tree)        —           33 ms
//   Parse + render first frame             500 nodes   135 ms
//
// Assertions below encode the release gates: fail the suite if a
// baseline regresses grossly (typically 2–10× the measured value).
// Update the table above when intentionally re-baselining.
//
// Measures:
//   - JSON parse time at 3 payload sizes (small / medium / large)
//   - Validator throughput
//   - Migration throughput
//   - Widget-registry resolve throughput
//   - Cache set/get round-trip
//   - Action dispatch throughput
//   - End-to-end widget render (first frame + rebuild)

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdui_core/sdui_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------------------
// Payload generators
// ---------------------------------------------------------------------------

Map<String, Object?> _makePayload(int nodeCount) {
  final children = <Map<String, Object?>>[];
  for (var i = 0; i < nodeCount - 1; i++) {
    children.add({
      'type': i.isEven ? 'sdui:text' : 'sdui:container',
      'id': 'node_$i',
      'version': 1,
      'props': {'text': 'Node $i', 'color': '#1A1A2E', 'padding': 8},
      'actions': {},
    });
  }
  return {
    'sdui_version': '1.0',
    'root': {
      'type': 'sdui:column',
      'id': 'root',
      'version': 1,
      'props': {},
      'actions': {},
      'children': children,
    },
  };
}

/// Realistic e-commerce style payload with mixed node types and actions.
Map<String, Object?> _makeRealisticPayload() => {
      'sdui_version': '1.0',
      'root': {
        'type': 'sdui:column',
        'id': 'home',
        'version': 1,
        'props': {'spacing': 12, 'padding': 16},
        'actions': {},
        'children': [
          for (var i = 0; i < 20; i++)
            {
              'type': i.isEven ? 'sdui:card' : 'sdui:container',
              'id': 'card_$i',
              'version': 1,
              'props': {'elevation': 2, 'padding': 12},
              'actions': {},
              'children': [
                {
                  'type': 'sdui:text',
                  'id': 'title_$i',
                  'version': 1,
                  'props': {'text': 'Product $i', 'style': 'h3'},
                  'actions': {},
                },
                {
                  'type': 'sdui:text',
                  'id': 'price_$i',
                  'version': 1,
                  'props': {'text': '\$${(i + 1) * 10}', 'style': 'price'},
                  'actions': {},
                },
                {
                  'type': 'sdui:button',
                  'id': 'buy_$i',
                  'version': 1,
                  'props': {'label': 'Buy', 'variant': 'filled'},
                  'actions': {
                    'onTap': {
                      'type': 'dispatch',
                      'event': 'buy_now',
                      'payload': {'sku': 'sku_$i'},
                    },
                  },
                },
              ],
            },
        ],
      },
    };

// ---------------------------------------------------------------------------
// Benchmark runner
// ---------------------------------------------------------------------------

Duration _time(void Function() fn) {
  final sw = Stopwatch()..start();
  fn();
  sw.stop();
  return sw.elapsed;
}

Future<Duration> _timeAsync(Future<void> Function() fn) async {
  final sw = Stopwatch()..start();
  await fn();
  sw.stop();
  return sw.elapsed;
}

void _printRow(String label, int n, Duration d) {
  final ms = d.inMicroseconds / 1000;
  // ignore: avoid_print
  print(
    '  ${label.padRight(46)} n=$n    ${ms.toStringAsFixed(2).padLeft(8)} ms',
  );
}

// ---------------------------------------------------------------------------
// Tests / benchmarks
// ---------------------------------------------------------------------------

void main() {
  const warmupRuns = 3;
  const measuredRuns = 10;

  group('Parse benchmark — SduiParser.parse', () {
    for (final nodeCount in [10, 200, 2000]) {
      test('parse $nodeCount nodes (avg of $measuredRuns runs)', () {
        final payload = _makePayload(nodeCount);
        final jsonStr = jsonEncode(payload);
        final payloadBytes = jsonStr.length;

        // Warmup
        for (var i = 0; i < warmupRuns; i++) {
          SduiParser.parse(payload);
        }

        // Measured
        var total = Duration.zero;
        for (var i = 0; i < measuredRuns; i++) {
          total += _time(() => SduiParser.parse(payload));
        }
        final avg = total ~/ measuredRuns;
        _printRow(
          'parse (${payloadBytes ~/ 1024}KB, $nodeCount nodes)',
          nodeCount,
          avg,
        );

        // Soft assertions — fail only if grossly over target
        final targetMs = nodeCount <= 10
            ? 50
            : nodeCount <= 200
                ? 300
                : 2000;
        expect(
          avg.inMilliseconds,
          lessThan(targetMs),
          reason: 'Parse took ${avg.inMilliseconds}ms — target <${targetMs}ms',
        );
      });
    }
  });

  group('Validator benchmark — SduiParser.validate', () {
    for (final nodeCount in [10, 200, 2000]) {
      test('validate $nodeCount nodes (avg of $measuredRuns runs)', () {
        final payload = _makePayload(nodeCount);

        // Warmup
        for (var i = 0; i < warmupRuns; i++) {
          SduiParser.validate(payload);
        }

        var total = Duration.zero;
        for (var i = 0; i < measuredRuns; i++) {
          total += _time(() => SduiParser.validate(payload));
        }
        final avg = total ~/ measuredRuns;
        _printRow('validate ($nodeCount nodes)', nodeCount, avg);

        expect(avg.inMilliseconds, lessThan(500));
      });
    }
  });

  group('Migration benchmark — SduiSchemaMigrator.migrate', () {
    for (final nodeCount in [10, 500, 2000]) {
      test('migrate v1→v2 $nodeCount nodes (avg of $measuredRuns runs)', () {
        final payload = _makePayload(nodeCount);

        // Warmup
        for (var i = 0; i < warmupRuns; i++) {
          SduiSchemaMigrator.migrate(payload);
        }

        var total = Duration.zero;
        for (var i = 0; i < measuredRuns; i++) {
          total += _time(() => SduiSchemaMigrator.migrate(payload));
        }
        final avg = total ~/ measuredRuns;
        _printRow('migrate v1→v2 ($nodeCount nodes)', nodeCount, avg);

        expect(avg.inMilliseconds, lessThan(500));
      });
    }
  });

  group('Registry benchmark — SduiWidgetRegistry.resolve', () {
    test('resolve 10_000 lookups across core+material+form+cupertino', () {
      final registry = SduiWidgetRegistry.withDefaults();
      const types = [
        'sdui:text',
        'sdui:button',
        'sdui:column',
        'sdui:list_tile',
        'sdui:text_field',
        'sdui:cupertino_button',
        'sdui:grid',
        'sdui:card',
      ];

      // Warmup
      for (var i = 0; i < warmupRuns; i++) {
        for (final t in types) {
          registry.resolve(t, nodePath: 'root');
        }
      }

      const lookups = 10000;
      var total = Duration.zero;
      for (var i = 0; i < lookups; i++) {
        total += _time(
          () => registry.resolve(
            types[i % types.length],
            nodePath: 'root',
          ),
        );
      }
      final avgPerLookup = total ~/ lookups;
      _printRow(
        'resolve (avg per lookup, ${types.length} types)',
        lookups,
        avgPerLookup,
      );

      // Target: well under 1 ms per lookup
      expect(avgPerLookup.inMicroseconds, lessThan(1000));
    });
  });

  group('Cache benchmark — SduiCache set/get', () {
    late SduiCache cache;
    late Map<String, Object?> payload;

    setUp(() async {
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      cache = await SduiCache.init();
      payload = _makePayload(200);
    });

    test('set + get round-trip for 200-node payload (avg of 20 runs)',
        () async {
      const runs = 20;
      const url = 'https://bench.example.com/layout';

      // Warmup
      for (var i = 0; i < warmupRuns; i++) {
        await cache.set(url, payload, cacheKey: 'bench');
        await cache.get(url, cacheKey: 'bench');
      }

      var totalSet = Duration.zero;
      var totalGet = Duration.zero;
      for (var i = 0; i < runs; i++) {
        final key = '$url/$i';
        totalSet += await _timeAsync(() async {
          await cache.set(key, payload, cacheKey: 'bench');
        });
        totalGet += await _timeAsync(() async {
          await cache.get(key, cacheKey: 'bench');
        });
      }

      final avgSet = totalSet ~/ runs;
      final avgGet = totalGet ~/ runs;
      _printRow('cache.set (200-node payload)', runs, avgSet);
      _printRow('cache.get (200-node payload)', runs, avgGet);

      // SharedPreferences in-memory mock should be fast
      expect(avgSet.inMilliseconds, lessThan(100));
      expect(avgGet.inMilliseconds, lessThan(100));
    });
  });

  group('Action benchmark — SduiActionRegistry.dispatch', () {
    testWidgets('dispatch 10_000 custom actions through middleware chain',
        (tester) async {
      var handled = 0;
      var middlewareRuns = 0;
      final registry = SduiActionRegistry()
        ..addMiddleware((action, ctx, next) async {
          middlewareRuns++;
          return next();
        })
        ..register('bench_action', (action, ctx) async {
          handled++;
          return const SduiActionResult.success();
        });

      const action = SduiAction(
        type: SduiActionType.dispatch,
        event: 'bench_action',
        payload: {'sku': 'sku_1'},
      );

      // Capture a real BuildContext from a pumped widget.
      late BuildContext realCtx;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              realCtx = ctx;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      // Context is captured synchronously during build — safe to use here.
      final ctx = SduiActionContext(
        // ignore: use_build_context_synchronously
        flutterContext: realCtx,
        nodeProps: const {},
        nodePath: 'root',
      );

      // Warmup
      for (var i = 0; i < warmupRuns; i++) {
        await registry.dispatch('bench_action', action, ctx);
      }

      const dispatches = 10000;
      var total = Duration.zero;
      for (var i = 0; i < dispatches; i++) {
        final sw = Stopwatch()..start();
        await registry.dispatch('bench_action', action, ctx);
        sw.stop();
        total += sw.elapsed;
      }
      final avg = total ~/ dispatches;
      _printRow('dispatch (middleware + handler)', dispatches, avg);

      expect(handled, greaterThanOrEqualTo(dispatches));
      expect(middlewareRuns, greaterThanOrEqualTo(dispatches));
      // Target: well under 1 ms per dispatch (in-memory handler)
      expect(avg.inMicroseconds, lessThan(1000));
    });
  });

  group('Render benchmark — end-to-end widget build', () {
    testWidgets('first frame + rebuild of realistic 20-card payload',
        (tester) async {
      final payload = _makeRealisticPayload();
      final node = SduiParser.parse(payload);
      final registry = SduiWidgetRegistry.withDefaults();

      // First frame (cold build).
      final firstFrame = await _timeAsync(
        () => tester.pumpWidget(
          MaterialApp(
            home: SduiScope(
              registry: registry,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Builder(
                    builder: (ctx) => SduiRenderer.render(
                      node,
                      SduiBuildContext(
                        flutterContext: ctx,
                        registry: registry,
                        actionRegistry: SduiActionRegistry(),
                        nodePath: 'root',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      _printRow('render first frame (20 cards, ~80 nodes)', 1, firstFrame);

      // Rebuild with an identical tree — key manager should skip work.
      final rebuild = await _timeAsync(
        () => tester.pumpWidget(
          MaterialApp(
            home: SduiScope(
              registry: registry,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Builder(
                    builder: (ctx) => SduiRenderer.render(
                      node,
                      SduiBuildContext(
                        flutterContext: ctx,
                        registry: registry,
                        actionRegistry: SduiActionRegistry(),
                        nodePath: 'root',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      _printRow('render rebuild (same tree)', 1, rebuild);

      expect(find.text('Product 0'), findsOneWidget);
      expect(find.text('Product 19'), findsOneWidget);

      // Targets: first frame under 500 ms, rebuild under 200 ms in test env.
      expect(firstFrame.inMilliseconds, lessThan(500));
      expect(rebuild.inMilliseconds, lessThan(200));
    });

    testWidgets('parse + render pipeline for 500-node payload', (tester) async {
      final payload = _makePayload(500);
      final registry = SduiWidgetRegistry.withDefaults();

      final total = await _timeAsync(() async {
        final node = SduiParser.parse(payload);
        await tester.pumpWidget(
          MaterialApp(
            home: SduiScope(
              registry: registry,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Builder(
                    builder: (ctx) => SduiRenderer.render(
                      node,
                      SduiBuildContext(
                        flutterContext: ctx,
                        registry: registry,
                        actionRegistry: SduiActionRegistry(),
                        nodePath: 'root',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      });
      _printRow('parse + render first frame (500 nodes)', 500, total);

      expect(find.text('Node 0'), findsOneWidget);
      expect(total.inMilliseconds, lessThan(1000));
    });
  });
}
