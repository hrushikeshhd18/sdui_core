import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sdui_core/sdui_core.dart';

void main() {
  group('HttpSduiTransport', () {
    test('fetch returns decoded map and sends Accept plus custom headers',
        () async {
      Map<String, String>? seenHeaders;
      final client = MockClient((request) async {
        seenHeaders = request.headers;
        return http.Response(
          jsonEncode({
            'sdui_version': '1.0',
            'root': {'type': 'sdui:text', 'id': 't1', 'version': 1},
          }),
          200,
        );
      });

      final transport = HttpSduiTransport(client: client, retryCount: 0);
      final result = await transport.fetch(
        'https://api.example.com/home',
        headers: const {'Authorization': 'Bearer abc'},
      );

      expect(result['sdui_version'], '1.0');
      expect(seenHeaders?['Accept'], 'application/json');
      expect(seenHeaders?['Authorization'], 'Bearer abc');
      await transport.dispose();
    });

    test('does not retry on explicit non-200 HTTP status', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response('Not Found', 404, reasonPhrase: 'Not Found');
      });

      final transport = HttpSduiTransport(
        client: client,
        retryDelay: const Duration(milliseconds: 1),
      );

      await expectLater(
        transport.fetch('https://api.example.com/missing'),
        throwsA(
          isA<SduiNetworkException>().having((e) => e.statusCode, 'code', 404),
        ),
      );
      expect(calls, 1);
    });

    test('throws SduiNetworkException when response JSON is not an object',
        () async {
      final client = MockClient((_) async => http.Response('[1, 2, 3]', 200));
      final transport = HttpSduiTransport(client: client, retryCount: 2);

      await expectLater(
        transport.fetch('https://api.example.com/list'),
        throwsA(isA<SduiNetworkException>()),
      );
    });

    test('retries transient errors and succeeds on subsequent attempt',
        () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        if (calls < 3) {
          throw Exception('temporary failure');
        }
        return http.Response(jsonEncode({'sdui_version': '1.0'}), 200);
      });

      final transport = HttpSduiTransport(
        client: client,
        retryDelay: const Duration(milliseconds: 1),
      );

      final result = await transport.fetch('https://api.example.com/flaky');
      expect(result['sdui_version'], '1.0');
      expect(calls, 3);
    });

    test('throws SduiNetworkException after exhausting all retries', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        throw Exception('offline');
      });

      final transport = HttpSduiTransport(
        client: client,
        retryCount: 2,
        retryDelay: const Duration(milliseconds: 1),
      );

      await expectLater(
        transport.fetch('https://api.example.com/down'),
        throwsA(isA<SduiNetworkException>()),
      );
      expect(calls, 3);
    });
  });
}
