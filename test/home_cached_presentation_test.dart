import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/home/data/model/home_catalogue_snapshot.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_card.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/shared/widgets/animated_add_to_cart_button.dart';
import 'package:new_coffee/shared/widgets/shimmer/catalog_skeletons.dart';
import 'package:new_coffee/shared/widgets/loading/app_skeletonizer.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_bundles_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_banner_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/banner_image.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/shared/utils/cache_manager.dart';
import 'package:new_coffee/shared/utils/persistent_catalogue_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/mock_product_repository.dart';
import 'support/memory_catalogue_cache.dart';

void main() {
  setUpAll(() async {
    final brandFont = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await brandFont.load();
    final iconFont = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await iconFont.load();
  });

  setUp(() {
    CacheManager().clear();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'cached product metadata uses production card with pending price',
    (tester) async {
      final cached = const HomeProductPresentation(
        id: 'cache_product_1',
        nameEn: 'Cached latte',
        descriptionEn: 'Oat milk',
        categoryEn: 'Coffee',
        image: '',
      ).toCardModel();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeClass.light(),
          home: Scaffold(
            body: SizedBox(
              key: const Key('cached-product-only'),
              width: ProductCard.stripWidth,
              height: ProductCard.cardHeight,
              child: ProductCard(
                product: cached,
                pricePending: true,
                showFavorite: false,
                enableExpandableTransition: false,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Cached latte'), findsOneWidget);
      expect(find.text(S.pricePending), findsOneWidget);
      expect(cached.price.isNaN, isTrue);
      expect(find.byType(ProductCard), findsOneWidget);
      expect(find.byType(AnimatedAddToCartIconButton), findsNothing);
      expect(find.text('0'), findsNothing);
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(
        find.byKey(const Key('cached-product-only')),
        matchesGoldenFile('screenshots/home-cached-product-only.png'),
      );
    },
  );

  testWidgets('loading and cached product cards share production geometry', (
    tester,
  ) async {
    const pending = HomeProductPresentation(
      id: 'cache_product_visual',
      nameEn: 'Cached latte',
      descriptionEn: 'Oat milk',
      categoryEn: 'Coffee',
      image: '',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(
          body: SizedBox(
            key: const Key('loading-cached-comparison'),
            width: ProductCard.stripWidth * 2 + AppSpacing.md,
            height: ProductCard.cardHeight,
            child: Row(
              children: [
                const ProductCardSkeleton(width: ProductCard.stripWidth),
                SizedBox(width: AppSpacing.md),
                SizedBox(
                  width: ProductCard.stripWidth,
                  child: ProductCard(
                    product: pending.toCardModel(),
                    pricePending: true,
                    showFavorite: false,
                    enableExpandableTransition: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(ProductCardSkeleton)).height,
      ProductCard.cardHeight,
    );
    expect(
      tester.getSize(find.byType(ProductCard).last).height,
      ProductCard.cardHeight,
    );
    expect(
      AppSkeletonizer.isActive(tester.element(find.byType(ProductCard).last)),
      isFalse,
    );
    await expectLater(
      find.byKey(const Key('loading-cached-comparison')),
      matchesGoldenFile('screenshots/home-loading-vs-cached-product.png'),
    );
  });

  testWidgets('cached bundle card shows pending price and disables purchase', (
    tester,
  ) async {
    final cache = PersistentCatalogueCache(
      preferences: SharedPreferences.getInstance,
    );
    final scope = '${AppLocale.instance.language.code}|base';
    await cache.write<HomeCatalogueSnapshot>(
      name: 'home_public',
      scope: scope,
      value: HomeCatalogueSnapshot(
        banners: const [],
        categories: const [],
        products: const [],
        bundles: [
          HomeBundlePresentation.fromBundle(
            const BundleModel(
              id: 'bundle-cached',
              nameEn: 'Morning pair',
              descriptionEn: 'Two coffees',
              productIds: [],
              price: 45,
              imageUrl: '',
            ),
          ),
        ],
      ),
      encode: (value) => value.toJson(),
    );
    final repo = _DelayedCoreRepository();
    final cubit = HomeCubit(repository: repo, persistentCache: cache);
    await cubit.stream.firstWhere(
      (state) => state.cachedPresentationBundles.isNotEmpty,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: BlocProvider.value(
          value: cubit,
          child: const Scaffold(body: HomeBundlesSection()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Morning pair'), findsOneWidget);
    expect(find.text(S.pricePending), findsOneWidget);
    expect(
      tester
          .widget<AnimatedAddToCartIconButton>(
            find.byType(AnimatedAddToCartIconButton),
          )
          .enabled,
      isFalse,
    );
    expect(
      cubit.state.cachedPresentationBundles.single.toCardModel().price.isNaN,
      isTrue,
    );
    await expectLater(
      find.byType(HomeBundlesSection),
      matchesGoldenFile('screenshots/home-cached-bundle.png'),
    );

    repo.products.complete(const []);
    repo.categories.complete(const []);
    await cubit.close();
  });

  testWidgets('Home bundle loading keeps the production bundle card geometry', (
    tester,
  ) async {
    final repo = _DelayedCoreRepository();
    final cubit = HomeCubit(
      repository: repo,
      persistentCache: memoryCatalogueCache(),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: BlocProvider.value(
          value: cubit,
          child: const Scaffold(
            body: SizedBox(
              width: 360,
              child: HomeBundlesSection(
                title: 'Loading bundles',
                forceSkeleton: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Loading bundles'), findsOneWidget);
    expect(find.byType(AppSkeletonizer), findsOneWidget);
    expect(find.byType(AnimatedAddToCartIconButton), findsAtLeastNWidgets(2));
    expect(
      tester.getSize(find.byType(ListView)).height,
      AppDimensions.bundleSectionHeight,
    );
    final addButtons = tester.widgetList<AnimatedAddToCartIconButton>(
      find.byType(AnimatedAddToCartIconButton),
    );
    expect(addButtons.every((button) => button.enabled == false), isTrue);
    repo.products.complete(const []);
    repo.categories.complete(const []);
    await cubit.close();
  });

  testWidgets('delayed banner metadata keeps its production slot geometry', (
    tester,
  ) async {
    final repository = _DelayedBannerRepository();
    final cubit = HomeCubit(
      repository: repository,
      persistentCache: memoryCatalogueCache(),
    );
    await cubit.stream.firstWhere(
      (state) => state.hasLoadedOnce && !state.isBannersResolved,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: BlocProvider.value(
          value: cubit,
          child: const Scaffold(
            body: SizedBox(
              width: 360,
              child: HomeBannerSection(height: 180, radius: 12),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(BannerImage), findsOneWidget);
    expect(tester.getSize(find.byType(BannerImage)).height, 180);
    expect(
      AppSkeletonizer.isActive(tester.element(find.byType(BannerImage))),
      isTrue,
    );
    repository.banners.complete(const []);
    await cubit.stream.firstWhere((state) => state.isBannersResolved);
    await tester.pump();
    expect(find.byType(BannerImage), findsNothing);
    await cubit.close();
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

class _DelayedBannerRepository extends MockProductRepository {
  final banners = Completer<List<BannerModel>>();

  @override
  Future<List<BannerModel>> getBanners({int limit = CatalogLimits.banners}) =>
      banners.future;
}
