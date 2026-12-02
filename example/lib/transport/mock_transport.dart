import 'package:sdui_core/sdui_core.dart';

/// Mock transport serving JSON for the example screens.
///
/// Uses Dart helper functions to build JSON — no external server needed.
class MockTransport implements SduiTransport {
  final _endpoints = <String, Map<String, dynamic> Function()>{
    '/home': _home,
    '/forms': _forms,
    '/error-boundary': _errors,
  };

  @override
  Future<Map<String, dynamic>> fetch(
    String url, {
    Map<String, String>? headers,
  }) async =>
      (_endpoints[Uri.tryParse(url)?.path ?? url] ?? _unknown)();

  @override
  Future<void> dispose() async {}

  Map<String, dynamic> _unknown() =>
      {'sdui_version': '1.0', 'error': 'Unknown endpoint'};
}

typedef J = Map<String, dynamic>;

int _idSeq = 0;
String _nextId(String prefix) => '${prefix}_${_idSeq++}';

J _root(List<J> children) => {
      'sdui_version': '1.0',
      'root': {
        'type': 'sdui:column',
        'id': 'root',
        'version': 1,
        'props': {'scrollDirection': 'vertical', 'spacing': 12},
        'children': [...children, _spacer()],
      },
    };

J _text(String id, String s, {String style = 'body', String? fontWeight}) => {
      'type': 'sdui:text',
      'id': id,
      'version': 1,
      'props': {
        'text': s,
        'style': style,
        if (fontWeight != null) 'fontWeight': fontWeight,
      },
    };

J _heading(String id, String s) => _text(id, '  $s', style: 'h3');
J _subheading(String id, String s) => _text(id, '  $s', style: 'h4');
J _caption(String id, String s) => _text(id, s, style: 'caption');
J _bold(String id, String s) => _text(id, s, fontWeight: 'bold');
J _body(String id, String s) => _text(id, s);

J _spacer() => {
      'type': 'sdui:padding',
      'id': _nextId('sp'),
      'version': 1,
      'props': {
        'padding': {'vertical': 24}
      },
    };

J _pad(String id, J child, {num? h, num? v}) => {
      'type': 'sdui:padding',
      'id': id,
      'version': 1,
      'props': {
        'padding': {
          if (h != null) 'horizontal': h,
          if (v != null) 'vertical': v
        }
      },
      'children': [child],
    };

// ---------------------------------------------------------------------------
// 1. Quick-Commerce Home
// ---------------------------------------------------------------------------

J _home() => _root([
      // Hero banner via custom myapp:banner widget
      {
        'type': 'myapp:banner',
        'id': 'hero',
        'version': 1,
        'props': {
          'imageUrl': 'https://picsum.photos/seed/hero/800/300',
          'title': 'Fresh groceries\nin 10 minutes',
          'subtitle': 'Free delivery on first order',
        },
      },
      _heading('cat_h', 'Shop by category'),
      {
        'type': 'sdui:list',
        'id': 'cats',
        'version': 1,
        'props': {'scrollDirection': 'horizontal', 'height': 96},
        'children': [
          _chip('fruits', '🍎', 'Fruits'),
          _chip('veggies', '🥦', 'Veggies'),
          _chip('dairy', '🥛', 'Dairy'),
          _chip('bakery', '🍞', 'Bakery'),
          _chip('drinks', '🧃', 'Drinks'),
        ],
      },
      {
        'type': 'sdui:grid',
        'id': 'grid',
        'version': 1,
        'props': {'columns': 2, 'spacing': 12, 'aspectRatio': 0.75},
        'children': [
          _product(
            'p1',
            'Organic Apples',
            r'$3.99',
            'https://picsum.photos/seed/apple/200/200',
          ),
          _product(
            'p2',
            'Whole Milk 2L',
            r'$2.49',
            'https://picsum.photos/seed/milk/200/200',
          ),
          _product(
            'p3',
            'Sourdough Bread',
            r'$4.99',
            'https://picsum.photos/seed/bread/200/200',
          ),
          _product(
            'p4',
            'Orange Juice',
            r'$3.29',
            'https://picsum.photos/seed/oj/200/200',
          ),
        ],
      },
      {
        'type': 'sdui:button',
        'id': 'cart_btn',
        'version': 1,
        'props': {'label': 'View Cart (3 items)', 'variant': 'elevated'},
        'actions': {
          'onTap': {
            'type': 'dispatch',
            'event': 'navigate_to_cart',
            'payload': {'source': 'cta'},
          },
        },
      },
    ]);

J _chip(String id, String emoji, String label) => {
      'type': 'sdui:padding',
      'id': id,
      'version': 1,
      'props': {
        'padding': {'all': 8}
      },
      'children': [
        {
          'type': 'sdui:card',
          'id': '${id}_c',
          'version': 1,
          'props': {'borderRadius': 12},
          'children': [
            {
              'type': 'sdui:padding',
              'id': '${id}_i',
              'version': 1,
              'props': {
                'padding': {'horizontal': 16, 'vertical': 12}
              },
              'children': [
                {
                  'type': 'sdui:column',
                  'id': '${id}_col',
                  'version': 1,
                  'props': {
                    'mainAxisSize': 'min',
                    'crossAxisAlignment': 'center',
                  },
                  'children': [
                    _text('${id}_e', emoji),
                    _text('${id}_l', label, style: 'caption'),
                  ],
                },
              ],
            },
          ],
        },
      ],
    };

J _product(String id, String name, String price, String img) => {
      'type': 'sdui:card',
      'id': id,
      'version': 1,
      'props': {'borderRadius': 12, 'elevation': 2},
      'children': [
        {
          'type': 'sdui:column',
          'id': '${id}_col',
          'version': 1,
          'props': {'crossAxisAlignment': 'stretch'},
          'children': [
            {
              'type': 'sdui:image',
              'id': '${id}_img',
              'version': 1,
              'props': {'url': img, 'height': 120, 'fit': 'cover'},
            },
            _pad('${id}_np', _bold('${id}_n', name), h: 8),
            _pad('${id}_pp', _body('${id}_p', price), h: 8),
          ],
        },
      ],
    };

// ---------------------------------------------------------------------------
// 2. Form Widget Showcase
// ---------------------------------------------------------------------------

J _forms() => _root([
      _heading('f_h', 'Widget Showcase'),
      _caption('f_sub', 'All SDUI form widgets in action'),
      _subheading('f_tf', 'Text Field'),
      {
        'type': 'sdui:text_field',
        'id': 'tf_name',
        'version': 1,
        'props': {'hint': 'Enter your name...', 'variant': 'outlined'},
      },
      _subheading('f_cb', 'Checkbox'),
      {
        'type': 'sdui:checkbox_list_tile',
        'id': 'cb_sub',
        'version': 1,
        'props': {'title': 'Subscribe to newsletter', 'value': true},
      },
      _subheading('f_sl', 'Slider'),
      {
        'type': 'sdui:slider',
        'id': 'sl_vol',
        'version': 1,
        'props': {'label': 'Volume', 'value': 50, 'min': 0, 'max': 100},
      },
      _subheading('f_dd', 'Dropdown'),
      {
        'type': 'sdui:dropdown',
        'id': 'dd_plan',
        'version': 1,
        'props': {
          'items': [
            {'label': 'Starter', 'value': 'starter'},
            {'label': 'Builder', 'value': 'builder'},
            {'label': 'Pro', 'value': 'pro'},
            {'label': 'Enterprise', 'value': 'enterprise'},
          ],
          'value': 'pro',
          'hint': 'Select plan',
        },
      },
      _subheading('f_sw', 'Switch'),
      {
        'type': 'sdui:switch',
        'id': 'sw_dark',
        'version': 1,
        'props': {'value': true},
      },
      _subheading('f_btn', 'Button Variants'),
      _btn('be', 'Elevated', 'elevated'),
      _btn('bo', 'Outlined', 'outlined'),
      _btn('bt', 'Text', 'text'),
      _btn('bf', 'Filled', 'filled'),
    ]);

J _btn(String id, String label, String variant) => {
      'type': 'sdui:button',
      'id': id,
      'version': 1,
      'props': {'label': label, 'variant': variant},
    };

// ---------------------------------------------------------------------------
// 3. Error Boundary Demo
// ---------------------------------------------------------------------------

J _errors() => _root([
      _heading('e_h', 'Error Boundary Demo'),
      _caption(
        'e_sub',
        'Bad nodes render debug tiles in debug mode without crashing '
            'surrounding nodes.',
      ),
      _body('e_s1', '✅ This renders fine'),
      // Unknown type — triggers unknown-widget debug tile
      {'type': 'sdui:unknown_type_xyz', 'id': 'e_bad', 'version': 1},
      _body('e_s2', '🛡️ Still renders after unknown node'),
      _body('e_lb', 'Throwing builder below — rest of screen survives:'),
      {
        'type': 'myapp:throws_on_build',
        'id': 'e_bp',
        'version': 1,
        'props': {'message': 'I always throw!'},
      },
      _body('e_s3', '✅ Screen still renders after crashed node'),
    ]);
