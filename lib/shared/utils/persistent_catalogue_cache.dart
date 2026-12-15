import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A value read back from [PersistentCatalogueCache] with the time it was
/// written, so callers can decide how to revalidate it.
class CatalogueCacheHit<T> {
  const CatalogueCacheHit({required this.value, required this.storedAt});

  final T value;
  final DateTime storedAt;
}

/// Disk-backed store for public catalogue data (categories, products, bundles).
///
/// Only non-financial catalogue content belongs here. Prices, stock,
/// availability, loyalty, cart and checkout data must always come from the
/// server, so callers must not persist them through this store.
///
/// Every entry is an envelope with a schema version, a scope key (locale,
/// branch, and so on), and the time it was written. An entry is discarded
/// when its version or scope does not match, when it is older than [maxAge],
/// or when it cannot be decoded. Storage is bounded by [maxEntries] and
/// [maxEntryBytes]. Failures are treated as a cache miss and never reach the
/// UI, because the network path stays the source of truth.
class PersistentCatalogueCache {
  PersistentCatalogueCache({
    Future<SharedPreferences> Function()? preferences,
    DateTime Function()? clock,
    this.maxAge = const Duration(hours: 24),
    this.maxEntries = 16,
    this.maxEntryBytes = 512 * 1024,
  }) : _preferences = preferences ?? SharedPreferences.getInstance,
       _clock = clock ?? DateTime.now;

  /// Shared instance used by the app. Tests build their own with a fake store.
  static final PersistentCatalogueCache shared = PersistentCatalogueCache();

  /// Bump when the envelope or any payload codec changes meaning.
  static const int schemaVersion = 1;

  static const String keyPrefix = 'catalogue_cache.v$schemaVersion.';

  final Future<SharedPreferences> Function() _preferences;
  final DateTime Function() _clock;
  final Duration maxAge;
  final int maxEntries;
  final int maxEntryBytes;

  /// Returns the entry for [name] in [scope], or null on any miss.
  Future<CatalogueCacheHit<T>?> read<T>({
    required String name,
    required String scope,
    required T Function(Object? json) decode,
  }) async {
    try {
      final prefs = await _preferences();
      final key = _key(name, scope);
      final raw = prefs.getString(key);
      if (raw == null) return null;
      final hit = _decodeEnvelope(raw, scope, decode);
      if (hit == null || _clock().difference(hit.storedAt) > maxAge) {
        await prefs.remove(key);
        return null;
      }
      return hit;
    } catch (_) {
      return null;
    }
  }

  /// Stores [value] under [name] in [scope]. Returns false when nothing was
  /// stored, for example because the payload exceeds [maxEntryBytes].
  Future<bool> write<T>({
    required String name,
    required String scope,
    required T value,
    required Object? Function(T value) encode,
    int? epoch,
  }) async {
    if (epoch != null && epoch != _epoch) return false;
    try {
      final prefs = await _preferences();
      if (epoch != null && epoch != _epoch) return false;
      final key = _key(name, scope);
      final raw = jsonEncode({
        'v': schemaVersion,
        'scope': scope,
        'at': _clock().millisecondsSinceEpoch,
        'data': encode(value),
      });
      if (raw.length > maxEntryBytes) {
        await prefs.remove(key);
        return false;
      }
      await prefs.setString(key, raw);
      await _evict(prefs);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Removes every catalogue entry, for example on sign-out.
  Future<void> clear() async {
    _epoch++;
    try {
      final prefs = await _preferences();
      for (final key in _catalogueKeys(prefs)) {
        await prefs.remove(key);
      }
    } catch (_) {
      // A failed clear leaves entries that are still scoped and expiring.
    }
  }

  /// Incremented by [clear]. A value fetched before a clear (for example a
  /// refresh that was still running at sign-out) must not be written back
  /// after it, so it is captured with [epoch] when the fetch starts.
  int get epoch => _epoch;
  int _epoch = 0;

  String _key(String name, String scope) => '$keyPrefix$name|$scope';

  Iterable<String> _catalogueKeys(SharedPreferences prefs) =>
      prefs.getKeys().where((key) => key.startsWith(keyPrefix));

  CatalogueCacheHit<T>? _decodeEnvelope<T>(
    String raw,
    String scope,
    T Function(Object? json) decode,
  ) {
    try {
      final envelope = jsonDecode(raw);
      if (envelope is! Map) return null;
      if (envelope['v'] != schemaVersion || envelope['scope'] != scope) {
        return null;
      }
      final at = envelope['at'];
      if (at is! int) return null;
      return CatalogueCacheHit<T>(
        value: decode(envelope['data']),
        storedAt: DateTime.fromMillisecondsSinceEpoch(at),
      );
    } catch (_) {
      return null;
    }
  }

  /// Drops the oldest catalogue entries beyond [maxEntries].
  Future<void> _evict(SharedPreferences prefs) async {
    final keys = _catalogueKeys(prefs).toList();
    if (keys.length <= maxEntries) return;
    final stamped = <MapEntry<String, int>>[];
    for (final key in keys) {
      final at = _storedAtOf(prefs.getString(key));
      if (at == null) {
        await prefs.remove(key);
      } else {
        stamped.add(MapEntry(key, at));
      }
    }
    stamped.sort((a, b) => a.value.compareTo(b.value));
    final excess = stamped.length - maxEntries;
    for (var i = 0; i < excess; i++) {
      await prefs.remove(stamped[i].key);
    }
  }

  int? _storedAtOf(String? raw) {
    if (raw == null) return null;
    try {
      final envelope = jsonDecode(raw);
      final at = envelope is Map ? envelope['at'] : null;
      return at is int ? at : null;
    } catch (_) {
      return null;
    }
  }
}
