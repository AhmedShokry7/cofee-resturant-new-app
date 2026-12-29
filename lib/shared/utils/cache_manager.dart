import 'dart:collection';

/// In-memory cache for data that barely moves during a session: products,
/// categories, banners, coupons.
///
/// Its purpose is to avoid asking Supabase for the same rows every time a
/// screen opens, which cuts the round trips and the load on the database as
/// concurrent customers grow.
///
/// Every entry carries an expiry ([defaultTtl]) so nothing stays served after
/// the admin changed it.
class CacheManager {
  CacheManager._();

  static final CacheManager _instance = CacheManager._();

  factory CacheManager() => _instance;

  final LinkedHashMap<String, _CacheEntry<dynamic>> _cache = LinkedHashMap();

  /// How long an entry is served to everyone (5 minutes).
  static const Duration defaultTtl = Duration(minutes: 5);

  /// Maximum number of in-memory entries retained by this process.
  static const int maxEntries = 512;

  /// The cached value for [key], or null when it was never stored or has
  /// expired.
  T? get<T>(String key, {Duration? ttl}) {
    final entry = _cache.remove(key);
    if (entry == null || !entry.expiry.isAfter(DateTime.now())) return null;
    // Reinsertion moves a hit to the newest position for bounded LRU eviction.
    _cache[key] = entry;
    return entry.value as T?;
  }

  /// Stores [value] under [key] with the expiry it is served for.
  void set<T>(String key, T value, {Duration? ttl}) {
    _removeExpiredEntries(DateTime.now());
    _cache.remove(key);
    _cache[key] = _CacheEntry(
      value: value,
      expiry: DateTime.now().add(ttl ?? defaultTtl),
    );
    while (_cache.length > maxEntries) {
      _cache.remove(_cache.keys.first);
    }
  }

  /// Drops one entry.
  void remove(String key) {
    _cache.remove(key);
  }

  /// Drops every cached value. Use this when cached data is no longer valid,
  /// such as after sign-out; bilingual catalogue values survive language changes.
  void clear() {
    _cache.clear();
  }

  /// Drops every key starting with [prefix], such as `categories_products_*`.
  void removeWhereStartingWith(String prefix) {
    final keys = _cache.keys.where((k) => k.startsWith(prefix)).toList();
    for (final key in keys) {
      _cache.remove(key);
    }
  }

  /// How many entries are held right now (for diagnostics).
  int get size {
    _removeExpiredEntries(DateTime.now());
    return _cache.length;
  }

  /// Whether [key] holds a value that has not expired.
  bool contains(String key) {
    final entry = _cache.remove(key);
    if (entry == null || !entry.expiry.isAfter(DateTime.now())) return false;
    _cache[key] = entry;
    return true;
  }

  void _removeExpiredEntries(DateTime now) {
    // Sweep on writes and diagnostics only. Reads validate the requested entry
    // in constant time; unrelated expired entries remain bounded by maxEntries.
    _cache.removeWhere((_, entry) => !entry.expiry.isAfter(now));
  }
}

/// One cached value and the moment it stops being served.
class _CacheEntry<T> {
  const _CacheEntry({required this.value, required this.expiry});

  final T value;
  final DateTime expiry;
}
