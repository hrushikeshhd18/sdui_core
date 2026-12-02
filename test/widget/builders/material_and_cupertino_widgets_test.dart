import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdui_core/sdui_core.dart';

import '../../helpers/mock_transport.dart';
import '../../helpers/test_helpers.dart';

void main() {
  group('Material widgets', () {
    testWidgets('renders list_tile, switch_tile, progress, and search_bar',
        (tester) async {
      final events = <String>[];
      final actions = SduiActionRegistry()
        ..register('tile_tap', (a, _) async {
          events.add(a.event);
          return const SduiActionResult.success();
        })
        ..register('toggle_setting', (a, _) async {
          events.add(a.event);
          return const SduiActionResult.success();
        });

      const node = SduiParentNode(
        id: 'col',
        type: 'sdui:column',
        version: 1,
        children: [
          SduiLeafNode(
            id: 'lt',
            type: 'sdui:list_tile',
            version: 1,
            props: {
              'title': 'Orders',
              'subtitle': 'Track packages',
              'icon': 'shopping_bag',
              'trailing': 'chevron_right',
            },
            actions: {
              'onTap': SduiAction(type: 'dispatch', event: 'tile_tap'),
            },
          ),
          SduiLeafNode(
            id: 'st',
            type: 'sdui:switch_tile',
            version: 1,
            props: {
              'title': 'Push alerts',
              'subtitle': 'Order updates',
              'value': true,
            },
            actions: {
              'onChange': SduiAction(type: 'dispatch', event: 'toggle_setting'),
            },
          ),
          SduiLeafNode(
            id: 'p_lin',
            type: 'sdui:progress',
            version: 1,
            props: {'value': 0.5},
          ),
          SduiLeafNode(
            id: 'p_circ',
            type: 'sdui:progress',
            version: 1,
            props: {'variant': 'circular', 'value': 0.8},
          ),
          SduiLeafNode(
            id: 'sb',
            type: 'sdui:search_bar',
            version: 1,
            props: {'hint': 'Search catalog'},
          ),
        ],
      );

      await pumpSduiWidget(tester, node, actionRegistry: actions);

      expect(find.text('Orders'), findsOneWidget);
      expect(find.text('Track packages'), findsOneWidget);
      expect(find.text('Push alerts'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(SearchBar), findsOneWidget);

      await tester.tap(find.text('Orders'));
      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(events, ['tile_tap', 'toggle_setting']);
    });

    testWidgets('renders app_bar, fab, bottom_nav, nav_rail, and tab_bar',
        (tester) async {
      final events = <String>[];
      final actions = SduiActionRegistry()
        ..register('fab_tap', (a, _) async {
          events.add(a.event);
          return const SduiActionResult.success();
        })
        ..register('nav_select', (a, _) async {
          events.add(a.event);
          return const SduiActionResult.success();
        });

      const appBarNode = SduiParentNode(
        id: 'ab',
        type: 'sdui:app_bar',
        version: 1,
        props: {'title': 'Catalog'},
      );
      const fabNode = SduiLeafNode(
        id: 'fab',
        type: 'sdui:fab',
        version: 1,
        props: {'label': 'Add', 'icon': 'add'},
        actions: {
          'onTap': SduiAction(type: 'dispatch', event: 'fab_tap'),
        },
      );
      const bottomNavNode = SduiLeafNode(
        id: 'bn',
        type: 'sdui:bottom_nav',
        version: 1,
        props: {
          'selectedIndex': 0,
          'items': [
            {'icon': 'home', 'label': 'Home'},
            {'icon': 'person', 'label': 'Profile'},
          ],
        },
        actions: {
          'onSelect': SduiAction(type: 'dispatch', event: 'nav_select'),
        },
      );
      const navRailNode = SduiLeafNode(
        id: 'nr',
        type: 'sdui:nav_rail',
        version: 1,
        props: {
          'selectedIndex': 0,
          'items': [
            {'icon': 'home', 'label': 'Feed'},
            {'icon': 'settings', 'label': 'Prefs'},
          ],
        },
      );
      const tabBarNode = SduiParentNode(
        id: 'tb',
        type: 'sdui:tab_bar',
        version: 1,
        props: {
          'tabs': [
            {'label': 'Tab A'},
            {'label': 'Tab B'},
          ],
        },
        children: [
          SduiLeafNode(
            id: 't1',
            type: 'sdui:text',
            version: 1,
            props: {'text': 'Content A'},
          ),
          SduiLeafNode(
            id: 't2',
            type: 'sdui:text',
            version: 1,
            props: {'text': 'Content B'},
          ),
        ],
      );

      final reg = SduiWidgetRegistry.withDefaults();
      await tester.pumpWidget(
        MaterialApp(
          home: SduiScope(
            registry: reg,
            actionRegistry: actions,
            child: const Scaffold(
              appBar: PreferredSize(
                preferredSize: Size.fromHeight(kToolbarHeight),
                child: SduiWidget(node: appBarNode),
              ),
              floatingActionButton: SduiWidget(node: fabNode),
              bottomNavigationBar: SduiWidget(node: bottomNavNode),
              body: Row(
                children: [
                  SduiWidget(node: navRailNode),
                  Expanded(child: SduiWidget(node: tabBarNode)),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Catalog'), findsOneWidget);
      expect(find.text('Add'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Feed'), findsOneWidget);
      expect(find.text('Content A'), findsOneWidget);

      await tester.tap(find.text('Add'));
      await tester.tap(find.text('Profile'));
      await tester.pump();
      expect(events, ['fab_tap', 'nav_select']);
    });

    testWidgets('show_bottom_sheet and show_dialog render SDUI overlays',
        (tester) async {
      final payload = <String, Object?>{
        'sdui_version': '1.0',
        'root': <String, Object?>{
          'type': 'sdui:column',
          'id': 'root',
          'version': 1,
          'children': [
            <String, Object?>{
              'type': 'sdui:button',
              'id': 'open_sheet',
              'version': 1,
              'props': {'label': 'Open Sheet'},
              'actions': {
                'onTap': {
                  'type': 'show_bottom_sheet',
                  'event': 'open_filters',
                  'payload': {
                    'content': {
                      'type': 'sdui:bottom_sheet',
                      'id': 'sheet',
                      'version': 1,
                      'props': {'padding': 16},
                      'children': [
                        {
                          'type': 'sdui:text',
                          'id': 'sheet_msg',
                          'version': 1,
                          'props': {'text': 'Sheet Body'},
                        },
                        {
                          'type': 'sdui:button',
                          'id': 'close_sheet',
                          'version': 1,
                          'props': {'label': 'Dismiss'},
                          'actions': {
                            'onTap': {
                              'type': 'dismiss_bottom_sheet',
                              'event': 'close',
                            },
                          },
                        },
                      ],
                    },
                  },
                },
              },
            },
            <String, Object?>{
              'type': 'sdui:button',
              'id': 'open_dlg',
              'version': 1,
              'props': {'label': 'Open Dialog'},
              'actions': {
                'onTap': {
                  'type': 'show_dialog',
                  'event': 'confirm_action',
                  'payload': {
                    'content': {
                      'type': 'sdui:dialog',
                      'id': 'dlg',
                      'version': 1,
                      'props': {
                        'title': 'Confirm',
                        'cancelLabel': 'Cancel',
                        'confirmLabel': 'OK',
                      },
                      'children': [
                        {
                          'type': 'sdui:text',
                          'id': 'dlg_msg',
                          'version': 1,
                          'props': {'text': 'Proceed?'},
                        },
                      ],
                    },
                  },
                },
              },
            },
          ],
        },
      };

      await tester.pumpWidget(
        MaterialApp(
          home: SduiScope(
            child: Scaffold(
              body: SduiScreen(
                url: 'https://test.example.com/overlays',
                transport: MockSduiTransport(payload),
                enableCache: false,
                parseInIsolate: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet Body'), findsOneWidget);

      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet Body'), findsNothing);

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm'), findsOneWidget);
      expect(find.text('Proceed?'), findsOneWidget);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Proceed?'), findsNothing);
    });
  });

  group('Cupertino widgets', () {
    testWidgets('renders all cupertino widget builders', (tester) async {
      final events = <String>[];
      final actions = SduiActionRegistry()
        ..register('cup_tap', (a, _) async {
          events.add(a.event);
          return const SduiActionResult.success();
        });

      const node = SduiParentNode(
        id: 'col',
        type: 'sdui:column',
        version: 1,
        children: [
          SduiLeafNode(
            id: 'cnb',
            type: 'sdui:cupertino_nav_bar',
            version: 1,
            props: {'title': 'Settings'},
          ),
          SduiLeafNode(
            id: 'cb',
            type: 'sdui:cupertino_button',
            version: 1,
            props: {'label': 'Continue', 'variant': 'filled'},
            actions: {
              'onTap': SduiAction(type: 'dispatch', event: 'cup_tap'),
            },
          ),
          SduiLeafNode(
            id: 'clt',
            type: 'sdui:cupertino_list_tile',
            version: 1,
            props: {'title': 'Account', 'subtitle': 'Signed in'},
          ),
          SduiLeafNode(
            id: 'csw',
            type: 'sdui:cupertino_switch',
            version: 1,
            props: {'value': true},
          ),
          SduiLeafNode(
            id: 'csl',
            type: 'sdui:cupertino_slider',
            version: 1,
            props: {'value': 0.4, 'min': 0.0, 'max': 1.0},
          ),
          SduiLeafNode(
            id: 'cact',
            type: 'sdui:cupertino_activity',
            version: 1,
            props: {'radius': 12.0},
          ),
          SduiParentNode(
            id: 'cdlg',
            type: 'sdui:cupertino_dialog',
            version: 1,
            props: {'title': 'Notice'},
            children: [
              SduiLeafNode(
                id: 'cdlg_txt',
                type: 'sdui:text',
                version: 1,
                props: {'text': 'Saved'},
              ),
            ],
          ),
        ],
      );

      await pumpSduiWidget(tester, node, actionRegistry: actions);

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);
      expect(find.byType(CupertinoSwitch), findsOneWidget);
      expect(find.byType(CupertinoSlider), findsOneWidget);
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pump();
      expect(events, ['cup_tap']);
    });
  });
}
