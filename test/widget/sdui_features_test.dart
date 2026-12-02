import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdui_core/sdui_core.dart';

import '../helpers/test_helpers.dart';

void main() {
  group('SduiController and SduiScreen.controlled', () {
    testWidgets('patchNode, clearPatch, clearAllPatches, and refresh work',
        (tester) async {
      var version = 1;
      final transport = _DynamicTransport(
        () => {
          'sdui_version': '1.0',
          'root': {
            'type': 'sdui:column',
            'id': 'root',
            'version': version,
            'children': [
              {
                'type': 'sdui:text',
                'id': 'title',
                'version': version,
                'props': {'text': 'Server v$version'},
              },
              {
                'type': 'sdui:text',
                'id': 'badge',
                'version': version,
                'props': {'text': '0'},
              },
            ],
          },
        },
      );

      final controller = SduiController(
        url: 'https://api.example.com/screen',
        transport: transport,
        enableCache: false,
        parseInIsolate: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SduiScope(
            child: Scaffold(
              body: SduiScreen.controlled(controller: controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Server v1'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);

      controller.patchNode('badge', {'text': '3'});
      await tester.pump();
      expect(find.text('3'), findsOneWidget);

      controller.patchNode('title', {'text': 'Local Title'});
      await tester.pump();
      expect(find.text('Local Title'), findsOneWidget);

      controller.clearPatch('title');
      await tester.pump();
      expect(find.text('Server v1'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      controller.clearAllPatches();
      await tester.pump();
      expect(find.text('0'), findsOneWidget);

      version = 2;
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Server v2'), findsOneWidget);

      controller.dispose();
    });

    testWidgets('transitions to errorWithCache banner when refresh fails',
        (tester) async {
      var shouldFail = false;
      final transport = _DynamicTransport(() {
        if (shouldFail) {
          throw SduiNetworkException(
            url: 'https://api.example.com/screen',
            message: 'Offline',
          );
        }
        return {
          'sdui_version': '1.0',
          'root': {
            'type': 'sdui:text',
            'id': 'cached_text',
            'version': 1,
            'props': {'text': 'Cached View'},
          },
        };
      });

      final controller = SduiController(
        url: 'https://api.example.com/screen',
        transport: transport,
        enableCache: false,
        parseInIsolate: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SduiScope(
            child: Scaffold(
              body: SduiScreen.controlled(controller: controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cached View'), findsOneWidget);

      shouldFail = true;
      await controller.refresh();
      await tester.pumpAndSettle();

      expect(controller.state, SduiScreenState.errorWithCache);
      expect(
        find.text('Showing cached content — refresh failed.'),
        findsOneWidget,
      );
      expect(find.text('Cached View'), findsOneWidget);

      controller.dispose();
    });
  });

  group('SduiBindings, SduiTheme, and scrollable layouts', () {
    testWidgets('SduiBindings toggles visible_if binding.* reactively',
        (tester) async {
      final bindings = SduiBindingsNotifier({'user.isPremium': false});
      final node = SduiParser.parse({
        'sdui_version': '1.0',
        'root': {
          'type': 'sdui:column',
          'id': 'root',
          'version': 1,
          'children': [
            {
              'type': 'sdui:text',
              'id': 'always',
              'version': 1,
              'props': {'text': 'Always visible'},
            },
            {
              'type': 'sdui:text',
              'id': 'vip',
              'version': 1,
              'props': {
                'text': 'VIP Badge',
                'visible_if': 'binding.user.isPremium',
              },
            },
          ],
        },
      });

      await tester.pumpWidget(
        MaterialApp(
          home: SduiBindings(
            notifier: bindings,
            child: SduiScope(
              child: Scaffold(body: SduiWidget(node: node)),
            ),
          ),
        ),
      );

      expect(find.text('Always visible'), findsOneWidget);
      expect(find.text('VIP Badge'), findsNothing);

      bindings.put('user.isPremium', true);
      await tester.pump();
      expect(find.text('VIP Badge'), findsOneWidget);
    });

    testWidgets('SduiTheme applies custom named text styles', (tester) async {
      final node = SduiParser.parse({
        'sdui_version': '1.0',
        'root': {
          'type': 'sdui:text',
          'id': 'promo',
          'version': 1,
          'props': {'text': 'Flash Sale', 'style': 'promo'},
        },
      });

      await tester.pumpWidget(
        MaterialApp(
          home: SduiTheme(
            styles: const {
              'promo': TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
            },
            child: SduiScope(
              child: Scaffold(body: SduiWidget(node: node)),
            ),
          ),
        ),
      );

      final textWidget = tester.widget<Text>(find.text('Flash Sale'));
      expect(textWidget.style?.fontSize, 30);
      expect(textWidget.style?.fontWeight, FontWeight.w800);
    });

    testWidgets('SduiWidget works without an ancestor SduiScope',
        (tester) async {
      final node = SduiParser.parse(kTextPayload);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SduiWidget(node: node)),
        ),
      );

      expect(find.text('Hello sdui_core'), findsOneWidget);
    });

    testWidgets('sdui:column scrolls vertically without overflow',
        (tester) async {
      final children = List.generate(
        30,
        (i) => {
          'type': 'sdui:text',
          'id': 'item_$i',
          'version': 1,
          'props': {'text': 'Row $i', 'fontSize': 24},
        },
      );
      final node = SduiParser.parse({
        'sdui_version': '1.0',
        'root': {
          'type': 'sdui:column',
          'id': 'scroll_col',
          'version': 1,
          'props': {'scrollDirection': 'vertical', 'spacing': 12},
          'children': children,
        },
      });

      await tester.pumpWidget(
        MaterialApp(
          home: SduiScope(
            child: Scaffold(body: SduiWidget(node: node)),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Row 29'), 200);
      expect(find.text('Row 29'), findsOneWidget);
    });
  });
}

final class _DynamicTransport implements SduiTransport {
  _DynamicTransport(this._builder);
  final Map<String, Object?> Function() _builder;

  @override
  Future<Map<String, Object?>> fetch(
    String url, {
    Map<String, String>? headers,
  }) async =>
      _builder();

  @override
  Future<void> dispose() async {}
}
