import 'dart:convert';

import 'package:sdui_core/sdui_core.dart' show SduiScreen;
import 'package:sdui_core/src/utils/sdui_logger.dart';
import 'package:sdui_core/src/widgets/sdui_screen.dart' show SduiScreen;
import 'package:shared_preferences/shared_preferences.dart';

/// Persistent layout cache for SDUI JSON payloads.
///
/// Initialise once at app startup:
/// ```dart
/// void main() async {
///   WidgetsFlutterBinding.ensureInitialized();
///   SduiCache.instance = await SduiCache.init();
///   runApp(const MyApp());
/// }
/// ```
///
/// [SduiScreen] uses the cache automatically when `enableCache` is `true`
/// (the default). Entries are isolated by URL plus either an explicit
/// `cacheKey` or a canonical hash of request `headers` so authenticated or
/// tenant-specific responses do not leak across accounts.
final class SduiCache {
  SduiCache._(SharedPreferences prefs) : _prefs = prefs;

  static const String _prefix = 'sdui_cache_';
  static const String _tsPrefix = 'sdui_ts_';

  final SharedPreferences _prefs;

  static SduiCache? _instance;

  /// The global cache instance. Access only after calling [init].
  static SduiCache get instance => _instance!;

  /// Whether [init] has been called.
  static bool get isInitialized => _instance != null;

  /// Initialises the cache and sets [instance].
  static Future<SduiCache> init() async {
    final prefs = await SharedPreferences.getInstance();
    return _instance = SduiCache._(prefs);
  }

  /// Builds a deterministic storage key suffix for [url], isolated by
  /// [cacheKey] when provided, or by [headers] otherwise.
  static String buildKey(
    String url, {
    String? cacheKey,
    Map<String, String>? headers,
  }) {
    final scope = _resolveScope(cacheKey: cacheKey, headers: headers);
    final canonical = jsonEncode(<String, Object?>{
      'url': url,
      if (scope != null) 'scope': scope,
    });
    return '${_sanitize(url)}_${_stableHash(canonical)}';
  }

  /// Returns the cached payload for [url], or `null` if not cached.
  Future<Map<String, Object?>?> get(
    String url, {
    String? cacheKey,
    Map<String, String>? headers,
  }) async {
    final key = buildKey(url, cacheKey: cacheKey, headers: headers);
    final raw = _prefs.getString('$_prefix$key');
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        SduiLogger.cache('HIT for $url');
        return Map<String, Object?>.from(decoded);
      }
    } on Exception catch (e) {
      SduiLogger.warn('Cache: failed to decode entry for $url', error: e);
    }
    return null;
  }

  /// Stores [payload] for [url] with the current timestamp.
  Future<void> set(
    String url,
    Map<String, Object?> payload, {
    String? cacheKey,
    Map<String, String>? headers,
  }) async {
    final k = buildKey(url, cacheKey: cacheKey, headers: headers);
    await _prefs.setString('$_prefix$k', jsonEncode(payload));
    await _prefs.setInt('$_tsPrefix$k', DateTime.now().millisecondsSinceEpoch);
    SduiLogger.cache('SET for $url');
  }

  /// Returns `true` if the cached entry for [url] is older than [maxAge].
  Future<bool> isStale(
    String url, {
    Duration maxAge = const Duration(minutes: 5),
    String? cacheKey,
    Map<String, String>? headers,
  }) async {
    final k = buildKey(url, cacheKey: cacheKey, headers: headers);
    final ts = _prefs.getInt('$_tsPrefix$k');
    if (ts == null) return true;
    final age =
        DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ts));
    return age > maxAge;
  }

  /// Removes the cache entry for [url] matching [cacheKey] / [headers].
  Future<void> invalidate(
    String url, {
    String? cacheKey,
    Map<String, String>? headers,
  }) async {
    final k = buildKey(url, cacheKey: cacheKey, headers: headers);
    await _prefs.remove('$_prefix$k');
    await _prefs.remove('$_tsPrefix$k');
    SduiLogger.cache('INVALIDATED $url');
  }

  /// Clears all cached payloads managed by this library.
  Future<void> clear() async {
    final keys = _prefs.getKeys();
    final toRemove = keys
        .where((k) => k.startsWith(_prefix) || k.startsWith(_tsPrefix))
        .toList();
    for (final k in toRemove) {
      await _prefs.remove(k);
    }
    SduiLogger.cache('CLEARED (${toRemove.length} entries)');
  }

  static Object? _resolveScope({
    String? cacheKey,
    Map<String, String>? headers,
  }) {
    if (cacheKey != null && cacheKey.isNotEmpty) {
      return <String, String>{'cacheKey': cacheKey};
    }
    if (headers == null || headers.isEmpty) return null;
    final entries = headers.entries
        .map((e) => [e.key.toLowerCase(), e.value])
        .toList()
      ..sort((a, b) => a[0].compareTo(b[0]));
    return entries;
  }

  static String _sanitize(String url) =>
      url.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');

  // Dual 32-bit FNV-1a digest over UTF-8 bytes; keeps arithmetic within 53-bit
  // integer bounds for JS/WASM compatibility without external dependencies.
  static String _stableHash(String input) {
    final bytes = utf8.encode(input);
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    for (final b in bytes) {
      h1 ^= b;
      h1 = _mul32(h1, 0x01000193);
    }
    for (var i = bytes.length - 1; i >= 0; i--) {
      h2 ^= bytes[i];
      h2 = _mul32(h2, 0x01000193);
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}'
        '${h2.toRadixString(16).padLeft(8, '0')}';
  }

  static int _mul32(int a, int b) {
    final ah = (a >> 16) & 0xFFFF;
    final al = a & 0xFFFF;
    final bh = (b >> 16) & 0xFFFF;
    final bl = b & 0xFFFF;
    return ((al * bl) + (((ah * bl + al * bh) & 0xFFFF) << 16)) & 0xFFFFFFFF;
  }
}
