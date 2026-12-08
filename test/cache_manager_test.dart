import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/shared/utils/cache_manager.dart';

void main() {
  final cache = CacheManager();

  setUp(cache.clear);

  test('expired entries are removed as the cache is written', () {
    cache.set('expired', 'old', ttl: Duration.zero);
    cache.set('fresh', 'current');

    expect(cache.get<String>('expired'), isNull);
    expect(cache.get<String>('fresh'), 'current');
    expect(cache.size, 1);
  });

  test('least recently used entries are evicted at the cache limit', () {
    for (var index = 0; index < CacheManager.maxEntries; index++) {
      cache.set('product_$index', index);
    }
    expect(cache.get<int>('product_0'), 0);

    cache.set('product_overflow', CacheManager.maxEntries);

    expect(cache.size, CacheManager.maxEntries);
    expect(cache.get<int>('product_0'), 0);
    expect(cache.get<int>('product_1'), isNull);
    expect(cache.get<int>('product_overflow'), CacheManager.maxEntries);
  });

  test('user purchase signal entries can be removed as a group', () {
    cache.set('home_purchase_signals_user-1_branch-1', {'coffee': 2});
    cache.set('home_purchase_signals_user-1_branch-2', {'tea': 1});
    cache.set('home_products_branch-1', const <String>[]);

    cache.removeWhereStartingWith('home_purchase_signals_');

    expect(
      cache.get<Map<String, int>>('home_purchase_signals_user-1_branch-1'),
      isNull,
    );
    expect(
      cache.get<Map<String, int>>('home_purchase_signals_user-1_branch-2'),
      isNull,
    );
    expect(cache.get<List<String>>('home_products_branch-1'), isEmpty);
  });
}
