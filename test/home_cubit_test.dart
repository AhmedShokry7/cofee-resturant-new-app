import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_event_request.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/home/presentation/views/banner_opener.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

import 'support/mock_product_repository.dart';

import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/batch_product_repository.dart';
import 'package:new_coffee/shared/utils/cache_manager.dart';

/// Home page loading contract.
///
/// Banners come only from the database (the mock carries none), and one
/// failing section must degrade with a named error instead of blanking the
/// whole page.
void main() {
  setUp(() {
    CacheManager().clear();
    SharedPreferences.setMockInitialValues({});
  });

  Future<HomeState> loadFinished(HomeCubit cubit) => cubit.stream.firstWhere(
    (s) => !s.isLoading && (s.bundles.isNotEmpty || s.isBundlesResolved),
  );

  test('loads catalogue sections from the repository', () async {
    final cubit = HomeCubit(repository: MockProductRepository());
    // Core home content is emitted before the independent bundle read ends.
    final state = await cubit.stream.firstWhere(
      (state) => !state.isLoading && state.bundles.isNotEmpty,
    );

    expect(
      state.banners,
      isEmpty,
      reason: 'mock carries no banners; they are DB-only',
    );
    expect(state.recommendationPool, isNotEmpty);
    expect(state.categories, isNotEmpty);
    expect(state.isCategoriesResolved, isTrue);
    expect(state.bundles, isNotEmpty);
    expect(state.error, isNull);
    await cubit.close();
  });

  testWidgets('a refused banner URL launch invokes its fallback', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'canLaunch') return true;
          if (call.method == 'launch') return false;
          fail('Unexpected URL launcher call: ${call.method}');
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final cubit = HomeCubit(repository: MockProductRepository());
    addTearDown(cubit.close);
    var fallbacks = 0;
    const banner = BannerModel(
      id: 'banner-1',
      image: 'fixture.png',
      target: BannerTarget.url,
      targetUrl: 'https://example.com/promotion',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  openBanner(context, banner, fallback: () => fallbacks++),
              child: const Text('Open promotion'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open promotion'));
    await tester.pumpAndSettle();

    expect(fallbacks, 1);
  });

  test('a failing banners source degrades instead of blanking home', () async {
    final cubit = HomeCubit(repository: _FailingBannersCatalog());
    final state = await cubit.stream.firstWhere(
      (state) =>
          state.hasLoadedOnce && state.degradedSections.contains('banners'),
    );

    expect(state.banners, isEmpty);
    expect(
      state.recommendationPool,
      isNotEmpty,
      reason: 'products must survive a banners failure',
    );
    expect(state.categories, isNotEmpty);
    expect(
      state.degradedSections,
      contains('banners'),
      reason: 'the machine name stays in the state; the screen localises it',
    );
    expect(state.error, isNot(contains('banners')));
    await cubit.close();
  });

  test(
    'an event reminder failure is handled while other home sections load',
    () async {
      final cubit = HomeCubit(
        repository: MockProductRepository(),
        eventRemindersLoader: () async =>
            throw StateError('optional reminder endpoint is unavailable'),
      );
      addTearDown(cubit.close);

      final state = await cubit.stream.firstWhere(
        (state) =>
            state.hasLoadedOnce &&
            state.degradedSections.contains('event_reminders'),
      );

      expect(state.eventReminders, isEmpty);
      expect(state.degradedSections, contains('event_reminders'));
    },
  );

  test(
    'optional home reads start only after catalog data is emitted',
    () async {
      final catalog = _DelayedProductsCatalog();
      final remindersStarted = Completer<void>();
      final cubit = HomeCubit(
        repository: catalog,
        eventRemindersLoader: () {
          if (!remindersStarted.isCompleted) remindersStarted.complete();
          return Future.value(const []);
        },
      );
      addTearDown(cubit.close);

      await Future<void>.delayed(Duration.zero);
      expect(remindersStarted.isCompleted, isFalse);

      catalog.products.complete(const <ProductModel>[]);
      await cubit.stream.firstWhere((state) => state.hasLoadedOnce);
      await remindersStarted.future;
      expect(remindersStarted.isCompleted, isTrue);
    },
  );

  test(
    'featured products arrive with prices while the larger catalog is pending',
    () async {
      final catalog = _DelayedProductsCatalog();
      final cubit = HomeCubit(repository: catalog);
      addTearDown(cubit.close);
      final state = await cubit.stream.firstWhere((s) => s.isFeaturedResolved);
      expect(catalog.products.isCompleted, isFalse);
      expect(state.featured, isNotEmpty);
      expect(
        state.featured.every((p) => p.price.isFinite && !p.presentationOnly),
        isTrue,
      );
      catalog.products.complete(const <ProductModel>[]);
      await cubit.load();
    },
  );

  test('popular uses global completed sales order with selected-branch priced products', () async {
    final catalog = _RankedSalesCatalog();
    final cubit = HomeCubit(repository: catalog, branchId: 'branch-a');
    addTearDown(cubit.close);
    final state = await cubit.stream.firstWhere((s) => s.isPopularResolved);
    expect(catalog.rankingBranches, [null]);
    expect(catalog.priceBranches, ['branch-a']);
    expect(state.popular.map((p) => p.id), ['sold-b', 'sold-a']);
    expect(state.popular.map((p) => p.price), [35, 19]);
    expect(state.popular.every((p) => !p.presentationOnly), isTrue);
    expect(catalog.products.isCompleted, isFalse);
    expect(state.featured.map((p) => p.id), isNot(contains('sold-b')));
    catalog.products.complete(const []);
    await cubit.load();
  });

  test('a stalled empty catalog exits loading without starting customer-only requests', () async {
    final catalog = _StalledCoreCatalog();
    var optionalReadStarted = false;
    final cubit = HomeCubit(
      repository: catalog,
      catalogReadTimeout: const Duration(milliseconds: 20),
      eventRemindersLoader: () {
        optionalReadStarted = true;
        return Completer<List<CustomerEventRequest>>().future;
      },
    );
    addTearDown(cubit.close);

    final state = await cubit.stream.firstWhere(
      (state) => !state.isLoading && state.hasNoContent,
    );

    expect(state.degradedSections, contains('products'));
    expect(state.degradedSections, contains('categories'));
    expect(state.isPersonalBundlesLoading, isFalse);
    expect(state.error, isNotNull);
    expect(optionalReadStarted, isFalse);
    expect(
      catalog.optionalReadStarted,
      isTrue,
      reason: 'public banner metadata is loaded independently',
    );
  });

  test(
    'pull-to-refresh reads past the cache, a plain reload does not',
    () async {
      final catalog = _CountingBannersCatalog();
      final cubit = HomeCubit(repository: catalog);
      await cubit.load();
      await cubit.stream.firstWhere((state) => state.isBannersResolved);
      expect(catalog.bannerReads, 1, reason: 'the cold start fills the cache');

      final cachedReload = cubit.load();
      await cachedReload;
      await cubit.stream.firstWhere((state) => state.isBannersResolved);
      expect(
        catalog.bannerReads,
        1,
        reason: 'a reload inside the TTL is answered from the cache',
      );

      await cubit.load(forceRefresh: true);
      expect(
        catalog.bannerReads,
        2,
        reason: 'the refresh gesture must reach the database it just cached',
      );
      await cubit.close();
    },
  );

  test(
    'an older refresh cannot replace the cache after a newer refresh',
    () async {
      final catalog = _OutOfOrderBannersCatalog();
      final cubit = HomeCubit(repository: catalog);
      await loadFinished(cubit);

      final olderRefresh = cubit.load(forceRefresh: true);
      await catalog.olderRefreshStarted.future;
      final newerRefresh = cubit.load(forceRefresh: true);
      await catalog.newerRefreshStarted.future;

      catalog.newer.complete(const [
        BannerModel(
          id: 'newer',
          image: '',
          target: BannerTarget.category,
          targetId: 'category-1',
        ),
      ]);
      await newerRefresh;

      catalog.older.complete(const [
        BannerModel(
          id: 'older',
          image: '',
          target: BannerTarget.category,
          targetId: 'category-1',
        ),
      ]);
      await olderRefresh;

      expect(cubit.state.banners.single.id, 'newer');
      expect(
        CacheManager().get<List<BannerModel>>('home_banners_v2')?.single.id,
        'newer',
        reason: 'a stale response must not poison the next cache-backed load',
      );
      await cubit.close();
    },
  );

  test(
    'a product banner is given its product when a tap asks for it',
    () async {
      final cubit = HomeCubit(repository: _CountingBannersCatalog());
      await loadFinished(cubit);

      const banner = BannerModel(
        id: 'pb',
        image: '',
        target: BannerTarget.product,
        targetId: '2',
      );
      expect(
        banner.targetProduct,
        isNull,
        reason: 'the home row carries the id, not the product',
      );

      final resolved = await cubit.resolveTarget(banner);
      expect(resolved.targetProduct?.id, '2');

      // Once the banner carries the row, pressing it again reads nothing.
      expect(identical(await cubit.resolveTarget(resolved), resolved), isTrue);
      await cubit.close();
    },
  );

  test(
    'banner taps reuse pending and ready reads only in the same branch',
    () async {
      final catalog = _DelayedTargetCatalog();
      final cubit = HomeCubit(repository: catalog);
      addTearDown(cubit.close);
      await loadFinished(cubit);
      const banner = BannerModel(
        id: 'pb',
        image: '',
        target: BannerTarget.product,
        targetId: '2',
      );
      cubit.prepareTarget(banner);
      expect(catalog.reads, 1);
      final tap = cubit.resolveTarget(banner);
      expect(catalog.reads, 1);
      catalog.ready.complete();
      expect((await tap).targetProduct?.id, '2');
      expect((await cubit.resolveTarget(banner)).targetProduct?.id, '2');
      expect(catalog.reads, 1);
      await cubit.setBranch('other');
      await cubit.resolveTarget(banner);
      expect(catalog.reads, 2);
    },
  );

  test('a bundle banner is given its bundle', () async {
    final cubit = HomeCubit(repository: _CountingBannersCatalog());
    await loadFinished(cubit);

    const banner = BannerModel(
      id: 'bb',
      image: '',
      target: BannerTarget.bundle,
      targetId: 'morning-duo',
    );
    expect((await cubit.resolveTarget(banner)).targetBundle?.id, 'morning-duo');
    await cubit.close();
  });

  test(
    'a category banner reads nothing, and a row that is gone reads nothing',
    () async {
      final cubit = HomeCubit(repository: _CountingBannersCatalog());
      await loadFinished(cubit);

      const category = BannerModel(
        id: 'cb',
        image: '',
        target: BannerTarget.category,
        targetId: 'cat-1',
      );
      expect(
        identical(await cubit.resolveTarget(category), category),
        isTrue,
        reason: 'the category page takes the id the banner already carries',
      );

      const gone = BannerModel(
        id: 'gb',
        image: '',
        target: BannerTarget.product,
        targetId: 'no-such-product',
      );
      expect(
        (await cubit.resolveTarget(gone)).targetProduct,
        isNull,
        reason: 'a row unpublished between the list and the tap leaves the banner as it came',
      );
      await cubit.close();
    },
  );
}

class _DelayedProductsCatalog extends MockProductRepository {
  final Completer<List<ProductModel>> products =
      Completer<List<ProductModel>>();

  @override
  Future<List<ProductModel>> getProducts({
    String? branchId,
    String? categoryId,
    int limit = CatalogLimits.products,
    int offset = 0,
  }) => products.future;
}

class _RankedSalesCatalog extends _DelayedProductsCatalog
    implements BatchProductRepository {
  final rankingBranches = <String?>[];
  final priceBranches = <String?>[];

  @override
  Future<List<BestSeller>> getBestSellers({
    String? branchId,
    Duration period = const Duration(days: 30),
    int limit = CatalogLimits.bestSellers,
  }) async {
    rankingBranches.add(branchId);
    return [
      for (final (id, count) in [
        ('sold-b', 9),
        ('unavailable', 8),
        ('inactive', 7),
        ('sold-a', 4),
      ])
        BestSeller(
          productId: id,
          nameAr: id,
          nameEn: id,
          unitsSold: count,
          revenue: count * 10,
        ),
    ];
  }

  @override
  Future<List<ProductModel>> getByIds(
    List<String> ids, {
    String? branchId,
  }) async {
    priceBranches.add(branchId);
    return const [
      ProductModel(id: 'sold-a', name: 'Sold A', price: 19, image: ''),
      ProductModel(id: 'sold-b', name: 'Sold B', price: 35, image: ''),
      ProductModel(
        id: 'unavailable',
        price: 20,
        image: '',
        isAvailableAtBranch: false,
      ),
      ProductModel(
        id: 'inactive',
        price: 20,
        image: '',
        isCatalogActive: false,
      ),
    ];
  }
}

class _StalledCoreCatalog extends _ForwardingCatalog {
  final Completer<List<ProductModel>> _products =
      Completer<List<ProductModel>>();
  final Completer<List<CategoryModel>> _categories =
      Completer<List<CategoryModel>>();
  bool optionalReadStarted = false;

  @override
  Future<List<ProductModel>> getProducts({
    String? branchId,
    String? categoryId,
    int limit = CatalogLimits.products,
    int offset = 0,
  }) => _products.future;

  @override
  Future<List<CategoryModel>> getCategories({bool includeInactive = false}) =>
      _categories.future;

  @override
  Future<List<BannerModel>> getBanners({int limit = CatalogLimits.banners}) {
    optionalReadStarted = true;
    return Completer<List<BannerModel>>().future;
  }

  @override
  Future<List<BundleModel>> getBundles({
    String? branchId,
    int limit = CatalogLimits.bundles,
  }) {
    optionalReadStarted = true;
    return Completer<List<BundleModel>>().future;
  }

  @override
  Future<List<FeaturedProduct>> getFeatured({
    String? branchId,
    int limit = CatalogLimits.featured,
  }) {
    optionalReadStarted = true;
    return Completer<List<FeaturedProduct>>().future;
  }
}

/// The mock catalogue, counting how often the banner query ran.
class _DelayedTargetCatalog extends _ForwardingCatalog {
  final ready = Completer<void>();
  int reads = 0;

  @override
  Future<ProductModel?> getById(String id, {String? branchId}) async {
    reads++;
    await ready.future;
    return super.getById(id, branchId: branchId);
  }
}

class _CountingBannersCatalog extends _ForwardingCatalog {
  int bannerReads = 0;

  @override
  Future<List<BannerModel>> getBanners({int limit = CatalogLimits.banners}) {
    bannerReads++;
    return _inner.getBanners(limit: limit);
  }
}

/// The mock catalogue, listing only the reads a home load performs.
///
/// Anything else answers loudly, so a new section on home cannot start reading a
/// source this file had not accounted for.
class _ForwardingCatalog implements CatalogRepository {
  _ForwardingCatalog() : _inner = MockProductRepository();

  final CatalogRepository _inner;

  @override
  Future<List<BestSeller>> getBestSellers({
    String? branchId,
    Duration period = const Duration(days: 30),
    int limit = CatalogLimits.bestSellers,
  }) => _inner.getBestSellers(branchId: branchId, period: period, limit: limit);

  @override
  Future<List<BannerModel>> getBanners({int limit = CatalogLimits.banners}) =>
      _inner.getBanners(limit: limit);

  @override
  Future<List<CategoryModel>> getCategories({bool includeInactive = false}) =>
      _inner.getCategories(includeInactive: includeInactive);

  @override
  Future<List<BundleModel>> getBundles({
    String? branchId,
    int limit = CatalogLimits.bundles,
  }) => _inner.getBundles(branchId: branchId, limit: limit);

  @override
  Future<List<FeaturedProduct>> getFeatured({
    String? branchId,
    int limit = CatalogLimits.featured,
  }) => _inner.getFeatured(branchId: branchId, limit: limit);

  @override
  Future<ProductModel?> getById(String id, {String? branchId}) =>
      _inner.getById(id, branchId: branchId);

  @override
  Future<BundleModel?> getBundleById(String id) => _inner.getBundleById(id);

  @override
  Future<List<ProductModel>> getProducts({
    String? branchId,
    String? categoryId,
    int limit = CatalogLimits.products,
    int offset = 0,
  }) => _inner.getProducts(
    branchId: branchId,
    categoryId: categoryId,
    limit: limit,
    offset: offset,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('home does not read ${invocation.memberName}');
}

/// Same catalogue, but the banner query throws.
class _FailingBannersCatalog extends _ForwardingCatalog {
  @override
  Future<List<BannerModel>> getBanners({int limit = CatalogLimits.banners}) =>
      throw StateError('banner source down');
}

class _OutOfOrderBannersCatalog extends _ForwardingCatalog {
  final Completer<void> olderRefreshStarted = Completer<void>();
  final Completer<void> newerRefreshStarted = Completer<void>();
  final Completer<List<BannerModel>> older = Completer<List<BannerModel>>();
  final Completer<List<BannerModel>> newer = Completer<List<BannerModel>>();
  int bannerReads = 0;

  @override
  Future<List<BannerModel>> getBanners({int limit = CatalogLimits.banners}) {
    bannerReads++;
    return switch (bannerReads) {
      1 => super.getBanners(limit: limit),
      2 => _waitForOlderRefresh(),
      3 => _waitForNewerRefresh(),
      _ => throw StateError('unexpected banner read $bannerReads'),
    };
  }

  Future<List<BannerModel>> _waitForOlderRefresh() {
    olderRefreshStarted.complete();
    return older.future;
  }

  Future<List<BannerModel>> _waitForNewerRefresh() {
    newerRefreshStarted.complete();
    return newer.future;
  }
}
