import 'package:sdui_core/sdui_core.dart'
    show HttpSduiTransport, SduiNetworkException;

/// Abstract transport layer for fetching SDUI payloads.
///
/// Swap the default [HttpSduiTransport] for a mock in tests or a custom
/// client (such as Dio or gRPC):
/// ```dart
/// SduiScreen(
///   url: 'https://api.example.com/layouts/home',
///   transport: MyCustomTransport(),
/// )
/// ```
abstract interface class SduiTransport {
  /// Fetches a UI payload once and returns it as a decoded JSON map.
  ///
  /// Throws [SduiNetworkException] on HTTP/network failure.
  Future<Map<String, Object?>> fetch(
    String url, {
    Map<String, String>? headers,
  });

  /// Releases underlying transport resources.
  Future<void> dispose();
}
