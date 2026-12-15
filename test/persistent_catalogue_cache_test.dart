import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/shared/utils/persistent_catalogue_cache.dart';

void main() {
  late DateTime now;

  PersistentCatalogueCache cacheWith({
    int maxEntries = 16,
    int maxEntryBytes = 512 * 1024,
    Duration maxAge = const Duration(hours: 24),
  }) => PersistentCatalogueCache(
    preferences: SharedPreferences.getInstance,
    clock: () => now,
    maxAge: maxAge,
    maxEntries: maxEntries,
    maxEntryBytes: maxEntryBytes,
  );

  Object? encodeList(List<String> value) => value;
  List<String> decodeList(Object? json) => (json as List).cast<String>();

  setUp(() {
    SharedPreferences.setMockInitialValues(const {});
    now = DateTime.utc(2026, 1, 1, 12);
  });

  test('round-trips a value under its name and scope', () async {
    final cache = cacheWith();
    expect(
      await cache.write(
        name: 'products',
        scope: 'en|base',
        value: const ['a', 'b'],
        encode: encodeList,
      ),
      isTrue,
    );

    final hit = await cache.read(
      name: 'products',
      scope: 'en|base',
      decode: decodeList,
    );
    expect(hit?.value, ['a', 'b']);
    expect(hit?.storedAt.isAtSameMomentAs(now), isTrue);
  });

  test('a different scope never reads another scope entry', () async {
    final cache = cacheWith();
    await cache.write(
      name: 'products',
      scope: 'en|branch-1',
      value: const ['a'],
      encode: encodeList,
    );

    expect(
      await cache.read(
        name: 'products',
        scope: 'ar|branch-1',
        decode: decodeList,
      ),
      isNull,
    );
    expect(
      await cache.read(
        name: 'products',
        scope: 'en|branch-2',
        decode: decodeList,
      ),
      isNull,
    );
  });

  test('an entry older than maxAge is a miss and is removed', () async {
    final cache = cacheWith(maxAge: const Duration(hours: 1));
    await cache.write(
      name: 'products',
      scope: 'en|base',
      value: const ['a'],
      encode: encodeList,
    );

    now = now.add(const Duration(hours: 2));
    expect(
      await cache.read(
        name: 'products',
        scope: 'en|base',
        decode: decodeList,
      ),
      isNull,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.startsWith('catalogue_cache.')), isEmpty);
  });

  test('a corrupted or wrong-version entry is a miss, not an error', () async {
    SharedPreferences.setMockInitialValues({
      '${PersistentCatalogueCache.keyPrefix}products|en|base': 'not json',
      '${PersistentCatalogueCache.keyPrefix}bundles|en|base':
          '{"v":0,"scope":"en|base","at":1,"data":[]}',
    });
    final cache = cacheWith();

    expect(
      await cache.read(name: 'products', scope: 'en|base', decode: decodeList),
      isNull,
    );
    expect(
      await cache.read(name: 'bundles', scope: 'en|base', decode: decodeList),
      isNull,
    );
  });

  test('a decoder that throws is a miss', () async {
    final cache = cacheWith();
    await cache.write(
      name: 'products',
      scope: 'en|base',
      value: const ['a'],
      encode: encodeList,
    );

    expect(
      await cache.read<List<String>>(
        name: 'products',
        scope: 'en|base',
        decode: (_) => throw const FormatException('bad'),
      ),
      isNull,
    );
  });

  test('an oversized payload is not stored', () async {
    final cache = cacheWith(maxEntryBytes: 64);
    final stored = await cache.write(
      name: 'products',
      scope: 'en|base',
      value: List.generate(100, (i) => 'item$i'),
      encode: encodeList,
    );

    expect(stored, isFalse);
    expect(
      await cache.read(name: 'products', scope: 'en|base', decode: decodeList),
      isNull,
    );
  });

  test('the oldest entries are evicted beyond maxEntries', () async {
    final cache = cacheWith(maxEntries: 2);
    for (var i = 0; i < 3; i++) {
      now = now.add(Duration(minutes: i));
      await cache.write(
        name: 'entry$i',
        scope: 'en|base',
        value: [ '$i' ],
        encode: encodeList,
      );
    }

    expect(
      await cache.read(name: 'entry0', scope: 'en|base', decode: decodeList),
      isNull,
    );
    expect(
      await cache.read(name: 'entry1', scope: 'en|base', decode: decodeList),
      isNotNull,
    );
    expect(
      await cache.read(name: 'entry2', scope: 'en|base', decode: decodeList),
      isNotNull,
    );
  });

  test('clear removes catalogue entries and leaves other keys alone', () async {
    SharedPreferences.setMockInitialValues({'user_pref': 'keep'});
    final cache = cacheWith();
    await cache.write(
      name: 'products',
      scope: 'en|base',
      value: const ['a'],
      encode: encodeList,
    );

    await cache.clear();

    expect(
      await cache.read(name: 'products', scope: 'en|base', decode: decodeList),
      isNull,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_pref'), 'keep');
  });
}
