// Lifecycle tests for the Categories snapshot cache: branch/locale isolation,
// network failure recovery, and sign-out while a refresh is in flight.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/categories_snapshot.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/categories/presentation/manager/categories/categories_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/shared/utils/persistent_catalogue_cache.dart';

import 'support/mock_product_repository.dart';

CategoryModel _cat(
  String id,
  String name, {
  int sortOrder = 0,
  DateTime? createdAt,
}) => CategoryModel(
  id: id,
  nameAr: name,
  nameEn: name,
  slug: id,
  icon: AppIcons.coffeeHot,
  sortOrder: sortOrder,
  createdAt: createdAt,
);

/// Repository whose responses each test controls. Records every call so tests
/// can assert which branch the request was made for.
class _Catalog extends MockProductRepository {
  List<CategoryModel> categories = [];
  List<ProductModel> products = [];
  List<BundleModel> bundles = [];
  Object? failWith;
  Completer<void>? gate;
  final List<String?> productBranches = [];

  @override
  Future<List<CategoryModel>> getCategories({
    bool includeInactive = false,
  }) async {
    if (gate != null) await gate!.future;
    if (failWith != null) throw failWith!;
    return categories;
  }

  @override
  Future<List<ProductModel>> getProducts({
    String? branchId,
    String? categoryId,
    int limit = 100,
    int offset = 0,
    String? search,
    bool withReviewSummaries = true,
  }) async {
    productBranches.add(branchId);
    return products;
  }

  @override
  Future<List<BundleModel>> getBundles({
    String? branchId,
    int limit = 100,
  }) async => bundles;
}

/// Real SharedPreferences adapter, so persistence and scope keys are exercised
/// as they are stored on the device.
Future<PersistentCatalogueCache> _realCache(DateTime Function() clock) async {
  return PersistentCatalogueCache(
    preferences: SharedPreferences.getInstance,
    clock: clock,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(const {});
    AppLocale.instance.setLanguage(AppLocale.instance.language);
  });

  group('network failure recovery', () {
    test(
      'shuffled numeric IDs are sorted numerically, including cache hits',
      () async {
        final cache = await _realCache(DateTime.now);
        final shuffled = _Catalog()
          ..categories = [
            '10',
            '2',
            '5',
            '1',
            '3',
          ].map((id) => _cat(id, 'Category $id')).toList();
        final first = CategoriesCubit(
          repository: shuffled,
          persistentCache: cache,
        );
        await first.load();
        expect(first.state.categories.map((c) => c.id), [
          '1',
          '2',
          '3',
          '5',
          '10',
        ]);
        await first.close();

        final offline = _Catalog()..failWith = StateError('offline');
        final restored = CategoriesCubit(
          repository: offline,
          persistentCache: cache,
        );
        addTearDown(restored.close);
        await restored.load();
        expect(restored.state.categories.map((c) => c.id), [
          '1',
          '2',
          '3',
          '5',
          '10',
        ]);
      },
    );

    test(
      'categories use descending creation time, independent of labels and UUID',
      () async {
        final cache = await _realCache(DateTime.now);
        final repo = _Catalog()
          ..categories = [
            _cat('a0000000', 'Second', createdAt: DateTime.utc(2026, 1, 2)),
            _cat('b0000000', 'First', createdAt: DateTime.utc(2026, 1, 1)),
          ];
        final cubit = CategoriesCubit(repository: repo, persistentCache: cache);
        addTearDown(cubit.close);
        await cubit.load();
        expect(cubit.state.categories.map((c) => c.label), ['Second', 'First']);
      },
    );

    test(
      'failed load with no cache shows an error, not an empty catalogue',
      () async {
        final repo = _Catalog()..failWith = StateError('offline');
        final cache = await _realCache(DateTime.now);
        final cubit = CategoriesCubit(repository: repo, persistentCache: cache);
        addTearDown(cubit.close);

        await cubit.load();

        expect(cubit.state.error, isNotNull);
        expect(cubit.state.categories, isEmpty);
        expect(cubit.state.isLoading, isFalse);
      },
    );

    test(
      'a failed refresh keeps only stale category labels on screen',
      () async {
        final cache = await _realCache(DateTime.now);
        final online = _Catalog()
          ..categories = [_cat('c1', 'Coffee')]
          ..products = [ProductModel(id: 'p1', price: 20, image: '')]
          ..bundles = [
            BundleModel(
              id: 'b1',
              title: 'Bundle',
              productIds: const [],
              price: 35,
            ),
          ];
        final first = CategoriesCubit(
          repository: online,
          persistentCache: cache,
        );
        await first.load();
        await first.close();

        final offline = _Catalog()..failWith = StateError('offline');
        final second = CategoriesCubit(
          repository: offline,
          persistentCache: cache,
        );
        addTearDown(second.close);
        await second.load();

        expect(second.state.categories.map((c) => c.id), ['c1']);
        expect(second.state.products, isEmpty);
        expect(second.state.bundles, isEmpty);
        expect(second.state.isStale, isTrue);
        expect(second.state.error, isNotNull);
      },
    );

    test(
      'legacy commercial cache fields are scrubbed before offline display',
      () async {
        final cache = await _realCache(DateTime.now);
        final scope = '${AppLocale.instance.language.code}|base';
        await cache.write(
          name: 'categories_upload_order_v3',
          scope: scope,
          value: <String, dynamic>{
            'categories': [_cat('c1', 'Coffee').toJson()],
            'products': [
              {'id': 'p1', 'price': 20, 'discount_percentage': 50},
            ],
            'bundles': [
              {'id': 'b1', 'bundle_price': 35},
            ],
          },
          encode: (value) => value,
        );

        final offline = _Catalog()..failWith = StateError('offline');
        final cubit = CategoriesCubit(
          repository: offline,
          persistentCache: cache,
        );
        addTearDown(cubit.close);
        await cubit.load();

        final scrubbed = await cache.read<Map<String, dynamic>>(
          name: 'categories_upload_order_v3',
          scope: scope,
          decode: (value) => Map<String, dynamic>.from(value as Map),
        );
        expect(cubit.state.categories.single.id, 'c1');
        expect(cubit.state.products, isEmpty);
        expect(cubit.state.bundles, isEmpty);
        expect(cubit.state.isStale, isTrue);
        expect(scrubbed?.value.keys, ['categories']);
      },
    );

    test(
      'expired cache does not leave the cubit previous commercial response',
      () async {
        var now = DateTime.utc(2026, 12, 22);
        final cache = await _realCache(() => now);
        final repo = _Catalog()
          ..categories = [_cat('c1', 'Coffee')]
          ..products = [ProductModel(id: 'p1', price: 20, image: '')]
          ..bundles = [
            BundleModel(
              id: 'b1',
              title: 'Bundle',
              productIds: const [],
              price: 35,
            ),
          ];
        final cubit = CategoriesCubit(repository: repo, persistentCache: cache);
        addTearDown(cubit.close);
        await cubit.load();
        expect(cubit.state.products, hasLength(1));
        expect(cubit.state.bundles, hasLength(1));

        now = now.add(const Duration(hours: 25));
        repo.failWith = StateError('offline');
        await cubit.load();

        expect(cubit.state.categories.single.id, 'c1');
        expect(cubit.state.products, isEmpty);
        expect(cubit.state.bundles, isEmpty);
        expect(cubit.state.isStale, isTrue);
        expect(cubit.state.error, isNotNull);
      },
    );
  });

  group('branch and locale isolation', () {
    test(
      'switching branch loads that branch and never shows the other one',
      () async {
        final cache = await _realCache(DateTime.now);
        final repo = _Catalog()..categories = [_cat('c1', 'Coffee')];
        final cubit = CategoriesCubit(repository: repo, persistentCache: cache);
        addTearDown(cubit.close);

        await cubit.setBranch('branch-a');
        await cubit.setBranch('branch-b');

        expect(repo.productBranches, ['branch-a', 'branch-b']);
        expect(cubit.branchId, 'branch-b');
      },
    );

    test('a snapshot stored for one branch is not read for another', () async {
      final cache = await _realCache(DateTime.now);
      final writer = CategoriesCubit(
        repository: _Catalog()..categories = [_cat('a', 'Branch A only')],
        persistentCache: cache,
        branchId: 'branch-a',
      );
      await writer.load();
      await writer.close();

      final reader = CategoriesCubit(
        repository: _Catalog()..failWith = StateError('offline'),
        persistentCache: cache,
        branchId: 'branch-b',
      );
      addTearDown(reader.close);
      await reader.load();

      expect(reader.state.categories, isEmpty);
    });

    test('a snapshot stored in one locale is not read in another', () async {
      final cache = await _realCache(DateTime.now);
      AppLocale.instance.setLanguage(AppLocale.instance.language);
      final writer = CategoriesCubit(
        repository: _Catalog()..categories = [_cat('c1', 'Coffee')],
        persistentCache: cache,
      );
      await writer.load();
      await writer.close();

      final scopeEn = '${AppLocale.instance.language.code}|base';
      final other = scopeEn == 'en|base' ? 'ar|base' : 'en|base';
      final hit = await cache.read<CategoriesSnapshot>(
        name: 'categories_upload_order_v3',
        scope: other,
        decode: CategoriesSnapshot.fromJson,
      );
      expect(hit, isNull);
    });
  });

  group('sign-out during an active refresh', () {
    test('a response that arrives after clear() is not written back', () async {
      final cache = await _realCache(DateTime.now);
      final gate = Completer<void>();
      final repo = _Catalog()
        ..categories = [_cat('c1', 'Coffee')]
        ..gate = gate;
      final cubit = CategoriesCubit(repository: repo, persistentCache: cache);
      addTearDown(cubit.close);

      final inFlight = cubit.load();
      // Sign-out clears the store while the refresh is still waiting.
      await cache.clear();
      gate.complete();
      await inFlight;

      final hit = await cache.read<CategoriesSnapshot>(
        name: 'categories_upload_order_v3',
        scope: '${AppLocale.instance.language.code}|base',
        decode: CategoriesSnapshot.fromJson,
      );
      expect(hit, isNull, reason: 'pre-sign-out response must not persist');
    });

    test('a load started after clear() persists normally', () async {
      final cache = await _realCache(DateTime.now);
      await cache.clear();
      final repo = _Catalog()..categories = [_cat('c1', 'Coffee')];
      final cubit = CategoriesCubit(repository: repo, persistentCache: cache);
      addTearDown(cubit.close);

      await cubit.load();
      await Future<void>.delayed(Duration.zero);

      final hit = await cache.read<CategoriesSnapshot>(
        name: 'categories_upload_order_v3',
        scope: '${AppLocale.instance.language.code}|base',
        decode: CategoriesSnapshot.fromJson,
      );
      expect(hit, isNotNull);
    });
  });

  group('in-flight de-duplication', () {
    test('two load() calls for the same scope share one request', () async {
      final cache = await _realCache(DateTime.now);
      final gate = Completer<void>();
      final repo = _Catalog()
        ..categories = [_cat('c1', 'Coffee')]
        ..gate = gate;
      final cubit = CategoriesCubit(repository: repo, persistentCache: cache);
      addTearDown(cubit.close);

      final a = cubit.load();
      final b = cubit.load();
      expect(identical(a, b), isTrue);
      gate.complete();
      await Future.wait([a, b]);
      expect(repo.productBranches.length, 1);
    });
  });
}
