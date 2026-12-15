import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:new_coffee/shared/utils/persistent_catalogue_cache.dart';

// Exercises the real SharedPreferences adapter (no fake store): the key
// layout, persisted envelope, and corruption recovery as stored on disk.
void main() {
  late DateTime now;
  late PersistentCatalogueCache cache;

  PersistentCatalogueCache build({Duration maxAge = const Duration(hours: 24)}) {
    return PersistentCatalogueCache(
      preferences: SharedPreferences.getInstance,
      clock: () => now,
      maxAge: maxAge,
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(const {});
    now = DateTime(2026, 1, 1, 12);
    cache = build();
  });

  Future<Set<String>> rawKeys() async =>
      (await SharedPreferences.getInstance()).getKeys();

  test('persists the envelope under the versioned prefix', () async {
    await cache.write<List<String>>(
      name: 'categories',
      scope: 'en|base',
      value: const ['a'],
      encode: (v) => v,
    );
    final keys = await rawKeys();
    expect(keys, contains('${PersistentCatalogueCache.keyPrefix}categories|en|base'));
  });

  test('branch, locale and account scopes never read each other', () async {
    for (final scope in ['en|base', 'ar|base', 'en|branch-1', 'en|base|user-2']) {
      await cache.write<String>(
        name: 'products',
        scope: scope,
        value: scope,
        encode: (v) => v,
      );
    }
    for (final scope in ['en|base', 'ar|base', 'en|branch-1', 'en|base|user-2']) {
      final hit = await cache.read<String>(
        name: 'products',
        scope: scope,
        decode: (j) => j as String,
      );
      expect(hit?.value, scope);
    }
    expect(
      await cache.read<String>(
        name: 'products',
        scope: 'ar|branch-1',
        decode: (j) => j as String,
      ),
      isNull,
    );
  });

  test('expiry is enforced on the persisted entry and removes it', () async {
    await cache.write<String>(
      name: 'home',
      scope: 'en|base',
      value: 'x',
      encode: (v) => v,
    );
    now = now.add(const Duration(hours: 25));
    expect(
      await cache.read<String>(name: 'home', scope: 'en|base', decode: (j) => j as String),
      isNull,
    );
    expect(
      (await rawKeys()).any((k) => k.contains('home')),
      isFalse,
    );
  });

  test('corrupted JSON on disk is a miss and is removed', () async {
    final prefs = await SharedPreferences.getInstance();
    final key = '${PersistentCatalogueCache.keyPrefix}categories|en|base';
    await prefs.setString(key, '{not json');
    expect(
      await cache.read<String>(name: 'categories', scope: 'en|base', decode: (j) => j as String),
      isNull,
    );
    expect(prefs.containsKey(key), isFalse);
  });

  test('wrong schema version on disk is a miss and is removed', () async {
    final prefs = await SharedPreferences.getInstance();
    final key = '${PersistentCatalogueCache.keyPrefix}categories|en|base';
    await prefs.setString(
      key,
      '{"v":999,"scope":"en|base","at":${now.millisecondsSinceEpoch},"data":"x"}',
    );
    expect(
      await cache.read<String>(name: 'categories', scope: 'en|base', decode: (j) => j as String),
      isNull,
    );
    expect(prefs.containsKey(key), isFalse);
  });

  test('an unrelated preference key survives clear()', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', 'dark');
    await cache.write<String>(
      name: 'home',
      scope: 'en|base',
      value: 'x',
      encode: (v) => v,
    );
    await cache.clear();
    expect(prefs.getString('theme_mode'), 'dark');
    expect(
      await cache.read<String>(name: 'home', scope: 'en|base', decode: (j) => j as String),
      isNull,
    );
  });
}
