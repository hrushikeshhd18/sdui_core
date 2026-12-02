import 'package:flutter_test/flutter_test.dart';
import 'package:sdui_core/sdui_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object?> _payload(String text) => {
      'sdui_version': '1.0',
      'root': {
        'type': 'sdui:text',
        'id': 'headline',
        'version': 1,
        'props': {'text': text},
        'actions': <String, Object?>{},
      },
    };

final class _HeaderAwareTransport implements SduiTransport {
  final Map<String, Map<String, Object?>> responsesByAuth;

  _HeaderAwareTransport(this.responsesByAuth);

  @override
  Future<Map<String, Object?>> fetch(
    String url, {
    Map<String, String>? headers,
  }) async {
    final auth = headers?['Authorization'] ?? '';
    return responsesByAuth[auth] ?? _payload('default');
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SduiCache.init();
    await SduiCache.instance.clear();
  });

  group('SduiCache isolation', () {
    const url = 'https://api.example.com/layouts/home';

    test('isolates cached payloads by explicit cacheKey', () async {
      await SduiCache.instance.set(
        url,
        _payload('User A'),
        cacheKey: 'user_a',
      );
      await SduiCache.instance.set(
        url,
        _payload('User B'),
        cacheKey: 'user_b',
      );

      final a = await SduiCache.instance.get(url, cacheKey: 'user_a');
      final b = await SduiCache.instance.get(url, cacheKey: 'user_b');
      final unscoped = await SduiCache.instance.get(url);

      expect(
        ((a!['root']! as Map)['props']! as Map)['text'],
        'User A',
      );
      expect(
        ((b!['root']! as Map)['props']! as Map)['text'],
        'User B',
      );
      expect(unscoped, isNull);
    });

    test('isolates cached payloads by request headers when cacheKey omitted',
        () async {
      await SduiCache.instance.set(
        url,
        _payload('Token 1'),
        headers: const {'Authorization': 'Bearer token_1', 'X-Tenant': 'acme'},
      );
      await SduiCache.instance.set(
        url,
        _payload('Token 2'),
        headers: const {'Authorization': 'Bearer token_2', 'X-Tenant': 'acme'},
      );

      final first = await SduiCache.instance.get(
        url,
        headers: const {'x-tenant': 'acme', 'authorization': 'Bearer token_1'},
      );
      final second = await SduiCache.instance.get(
        url,
        headers: const {'Authorization': 'Bearer token_2', 'X-Tenant': 'acme'},
      );

      expect(
        ((first!['root']! as Map)['props']! as Map)['text'],
        'Token 1',
      );
      expect(
        ((second!['root']! as Map)['props']! as Map)['text'],
        'Token 2',
      );
    });

    test('explicit cacheKey takes precedence over rotating headers', () async {
      await SduiCache.instance.set(
        url,
        _payload('Stable user layout'),
        cacheKey: 'user_42',
        headers: const {'Authorization': 'Bearer jwt_v1'},
      );

      final afterTokenRotation = await SduiCache.instance.get(
        url,
        cacheKey: 'user_42',
        headers: const {'Authorization': 'Bearer jwt_v2'},
      );

      expect(
        ((afterTokenRotation!['root']! as Map)['props']! as Map)['text'],
        'Stable user layout',
      );
    });

    test('invalidate removes only the matching scoped entry', () async {
      await SduiCache.instance.set(url, _payload('A'), cacheKey: 'a');
      await SduiCache.instance.set(url, _payload('B'), cacheKey: 'b');

      await SduiCache.instance.invalidate(url, cacheKey: 'a');

      expect(await SduiCache.instance.get(url, cacheKey: 'a'), isNull);
      expect(await SduiCache.instance.get(url, cacheKey: 'b'), isNotNull);
    });
  });

  group('SduiController cache isolation', () {
    const url = 'https://api.example.com/layouts/account';

    test('does not serve user A cached layout to user B', () async {
      final transport = _HeaderAwareTransport({
        'Bearer user_a': _payload('Account A'),
        'Bearer user_b': _payload('Account B'),
      });

      final controllerA = SduiController(
        url: url,
        transport: transport,
        headers: const {'Authorization': 'Bearer user_a'},
        parseInIsolate: false,
      );
      await controllerA.load();
      expect(controllerA.node?.props['text'], 'Account A');

      // Wait briefly for the unawaited cache write to complete.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      controllerA.dispose();

      final controllerB = SduiController(
        url: url,
        transport: transport,
        headers: const {'Authorization': 'Bearer user_b'},
        parseInIsolate: false,
      );

      final seenTexts = <String?>[];
      controllerB.addListener(() {
        seenTexts.add(controllerB.node?.props['text'] as String?);
      });

      await controllerB.load();
      expect(seenTexts, isNot(contains('Account A')));
      expect(controllerB.node?.props['text'], 'Account B');
      controllerB.dispose();
    });
  });
}
