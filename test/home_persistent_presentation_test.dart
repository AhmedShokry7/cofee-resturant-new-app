import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/home/data/model/home_catalogue_snapshot.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/shared/utils/cache_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_catalogue_cache.dart';
import 'support/mock_product_repository.dart';

void main() {
  setUp(() {
    CacheManager().clear();
    SharedPreferences.setMockInitialValues({});
  });

  test('cold Home hydration exposes product and bundle presentation before refresh', () async {
    final cache = memoryCatalogueCache();
    final writer = HomeCubit(
      repository: MockProductRepository(),
      persistentCache: cache,
    );
    await writer.stream.firstWhere(
      (state) =>
          state.isProductsResolved &&
          state.isBannersResolved &&
          state.isBundlesResolved,
    );

    final deadline = DateTime.now().add(const Duration(seconds: 2));
    var snapshot = await cache.read<HomeCatalogueSnapshot>(
      name: 'home_public',
      scope: '${AppLocale.instance.language.code}|base',
      decode: HomeCatalogueSnapshot.fromJson,
    );
    while (snapshot == null && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      snapshot = await cache.read<HomeCatalogueSnapshot>(
        name: 'home_public',
        scope: '${AppLocale.instance.language.code}|base',
        decode: HomeCatalogueSnapshot.fromJson,
      );
    }
    expect(snapshot, isNotNull);
    expect(snapshot!.value.products, isNotEmpty);
    expect(snapshot.value.bundles, isNotEmpty);
    expect(
      snapshot.value.toJson()['products'].toString(),
      isNot(contains('price')),
    );
    expect(
      snapshot.value.toJson()['bundles'].toString(),
      isNot(contains('bundle_price')),
    );
    // Exercise a valid partial snapshot where product/bundle presentation is
    // present but categories have not yet been published.
    await cache.write<HomeCatalogueSnapshot>(
      name: 'home_public',
      scope: '${AppLocale.instance.language.code}|base',
      value: HomeCatalogueSnapshot(
        banners: snapshot.value.banners,
        categories: const [],
        products: snapshot.value.products,
        bundles: snapshot.value.bundles,
      ),
      encode: (value) => value.toJson(),
    );
    CacheManager().clear();
    await writer.close();

    final delayed = _DelayedCoreRepository();
    final reader = HomeCubit(repository: delayed, persistentCache: cache);
    final hydrated = await reader.stream.firstWhere(
      (state) =>
          state.cachedPresentationProducts.isNotEmpty &&
          state.cachedPresentationBundles.isNotEmpty,
    );
    expect(hydrated.hasLoadedOnce, isTrue);
    expect(hydrated.isLoading, isFalse);
    expect(hydrated.categories, isEmpty);
    expect(hydrated.isCategoriesResolved, isFalse);
    expect(
      hydrated.cachedPresentationProducts.first.toCardModel().price.isNaN,
      isTrue,
    );
    expect(
      hydrated.cachedPresentationBundles.first.toCardModel().presentationOnly,
      isTrue,
    );

    delayed.products.completeError(StateError('offline refresh'));
    delayed.categories.completeError(StateError('offline refresh'));
    final degraded = await reader.stream.firstWhere(
      (state) => state.degradedSections.contains('products'),
    );
    expect(degraded.cachedPresentationProducts, isNotEmpty);
    expect(degraded.cachedPresentationBundles, isNotEmpty);
    await reader.close();
  });
}

class _DelayedCoreRepository extends MockProductRepository {
  final products = Completer<List<ProductModel>>();
  final categories = Completer<List<CategoryModel>>();

  @override
  Future<List<ProductModel>> getProducts({
    String? branchId,
    String? categoryId,
    int limit = CatalogLimits.products,
    int offset = 0,
  }) => products.future;

  @override
  Future<List<CategoryModel>> getCategories({bool includeInactive = false}) =>
      categories.future;
}
