import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdui_core/sdui_core.dart';

// ignore: avoid_relative_lib_imports
import '../../example/lib/main.dart';
// ignore: avoid_relative_lib_imports
import '../../example/lib/transport/mock_transport.dart';

Future<void> _pumpAndWaitForIsolate(WidgetTester tester) async {
  // SduiScreen defaults to parseInIsolate: true, which uses compute().
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
  await tester.pumpAndSettle();
}

void main() {
  group('ExampleApp', () {
    testWidgets('renders hub and navigates through Home and Widget Showcase',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ExampleApp());
      await tester.pumpAndSettle();

      expect(find.text('sdui_core Examples'), findsOneWidget);
      expect(find.text('Quick-Commerce Home'), findsOneWidget);
      expect(find.text('Widget Showcase'), findsOneWidget);
      expect(find.text('Error Boundary'), findsOneWidget);

      // 1. Open Quick-Commerce Home (/home)
      await tester.tap(find.text('Quick-Commerce Home'));
      await tester.pump();
      await _pumpAndWaitForIsolate(tester);

      expect(find.text('Fresh groceries\nin 10 minutes'), findsOneWidget);
      expect(find.textContaining('Shop by category'), findsOneWidget);
      expect(find.text('Fruits'), findsOneWidget);
      expect(find.text('Organic Apples'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('View Cart (3 items)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('View Cart (3 items)'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Navigate back to hub
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. Open Widget Showcase (/forms)
      await tester.tap(find.text('Widget Showcase'));
      await tester.pump();
      await _pumpAndWaitForIsolate(tester);

      expect(find.text('All SDUI form widgets in action'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.byType(DropdownButton<String>), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Ada Lovelace');
      await tester.scrollUntilVisible(
        find.text('Filled'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Elevated'), findsOneWidget);
      expect(find.text('Outlined'), findsOneWidget);
      expect(find.text('Text'), findsOneWidget);
      expect(find.text('Filled'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Error Boundary screen isolates unknown and throwing nodes',
        (tester) async {
      await tester.pumpWidget(const ExampleApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Error Boundary'));
      await tester.pump();
      await _pumpAndWaitForIsolate(tester);

      // SduiRenderer intentionally reports the throwing builder error in debug mode.
      final reported = tester.takeException();
      expect(reported, isNotNull);

      expect(find.text('✅ This renders fine'), findsOneWidget);
      expect(
        find.textContaining('sdui:unknown_type_xyz'),
        findsOneWidget,
      );
      expect(find.text('🛡️ Still renders after unknown node'), findsOneWidget);
      expect(
        find.textContaining('myapp:throws_on_build'),
        findsOneWidget,
      );
      expect(
        find.text('✅ Screen still renders after crashed node'),
        findsOneWidget,
      );
    });

    test('MockTransport handles all example routes and unknown fallback',
        () async {
      final transport = MockTransport();
      final home = await transport.fetch('https://api.example.com/home');
      final forms = await transport.fetch('https://api.example.com/forms');
      final errors =
          await transport.fetch('https://api.example.com/error-boundary');
      final unknown = await transport.fetch('https://api.example.com/missing');

      expect(SduiParser.validate(home).isValid, isTrue);
      expect(SduiParser.validate(forms).isValid, isTrue);
      expect(SduiParser.validate(errors).isValid, isTrue);
      expect(unknown['error'], 'Unknown endpoint');
      await transport.dispose();
    });
  });
}
