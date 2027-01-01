import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/di/branch_cubit_binding.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/bundles/data/bundle_pricing.dart'
    as pricing;
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/data/model/home_catalogue_snapshot.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/batch_product_repository.dart';
import 'package:new_coffee/features/weather/data/model/weather_model.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/customer_bundles/data/model/customer_bundle.dart';
import 'package:new_coffee/features/customer_bundles/data/repositories/customer_bundle_repository.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_event_request.dart';
import 'package:new_coffee/features/customer_reservations/data/repositories/customer_reservation_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/supabase_product_repository.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/repositories/supabase_order_repository.dart';
import 'package:new_coffee/shared/utils/cache_manager.dart';
import 'package:new_coffee/shared/utils/persistent_catalogue_cache.dart';
import 'package:new_coffee/core/locale/app_locale.dart';

part 'home_state.dart';

/// Loads everything the home screen renders.
///
/// Before this, each of the seven home widgets called a Dart getter directly
/// during build, so the data was fixed at compile time and could not change
/// without a release. One cubit loads it once and every widget reads the same
/// snapshot, which is also one round trip instead of seven.
///
/// Sections that rarely move (banners, categories, bundles, featured rows) are
/// kept in [CacheManager] for its TTL, so reopening the page costs no queries.
/// A pull-to-refresh is the exception: it passes [load.forceRefresh] and goes
/// to the database, because a refresh gesture that hands back the cache it just
/// read is a gesture that does nothing.
class HomeCubit extends Cubit<HomeState> {
  HomeCubit({
    required this._repository,
    this.branchId,
    BranchCubit? branchCubit,
    this.eventRemindersLoader,
    this.catalogReadTimeout = const Duration(seconds: 12),
    PersistentCatalogueCache? persistentCache,
  }) : _persistentCache = persistentCache ?? PersistentCatalogueCache.shared,
       super(const HomeState()) {
    if (branchCubit != null) _branchBinding.bind(branchCubit, setBranch);
    load();
  }

  final CatalogRepository _repository;
  final Future<List<CustomerEventRequest>> Function()? eventRemindersLoader;
  final Duration catalogReadTimeout;
  final PersistentCatalogueCache _persistentCache;
  CustomerReservationRepository? _reservationRepository;
  late final CustomerBundleRepository _customerBundleRepository =
      CustomerBundleRepository();
  late final SupabaseProductRepository _customerBundleProductRepository =
      SupabaseProductRepository();
  final BranchCubitBinding _branchBinding = BranchCubitBinding();

  /// Branch whose prices and availability apply. Null until the customer picks.
  ///
  /// Mutable so [setBranch] can switch it. It was final before, which meant
  /// setBranch reloaded with the old value and silently did nothing.
  String? branchId;
  int _loadGeneration = 0;
  Future<void>? _loadInFlight;
  String? _loadInFlightScope;
  int _personalBundleGeneration = 0;
  Future<void>? _personalBundleInFlight;
  String? _loadedPersonalBundleUserId;
  String? _loadedPersonalBundleBranchId;
  String? _loadingPersonalBundleUserId;
  String? _loadingPersonalBundleBranchId;

  /// Candidate rows behind the recommendations strip.
  ///
  /// The strip itself shows [HomeState.maxRecommendations]; the pool is wider so
  /// the weather rule and the favourites have something to promote, and narrow
  /// enough that home never pulls the whole menu.
  static const int recommendationPoolSize = 30;

  Future<void> load({bool forceRefresh = false}) {
    final scope = '${AppLocale.instance.language.code}|${branchId ?? 'base'}';
    final current = _loadInFlight;
    if (!forceRefresh && current != null && _loadInFlightScope == scope) {
      return current;
    }
    final request = _loadInternal(forceRefresh: forceRefresh);
    _loadInFlight = request;
    _loadInFlightScope = scope;
    void clearInFlight() {
      if (identical(_loadInFlight, request)) {
        _loadInFlight = null;
        _loadInFlightScope = null;
      }
    }

    unawaited(
      request.then<void>(
        (_) => clearInFlight(),
        onError: (error, stack) {
          clearInFlight();
        },
      ),
    );
    return request;
  }

  Future<void> _loadInternal({bool forceRefresh = false}) async {
    final generation = ++_loadGeneration;
    _preparedTargets.clear();
    final selectedBranch = branchId;
    final scope = '${AppLocale.instance.language.code}|${branchId ?? 'base'}';
    final cacheEpoch = _persistentCache.epoch;
    emit(
      state.copyWith(
        isLoading: true,
        isBannersResolved: forceRefresh && state.banners.isNotEmpty,
        isCategoriesResolved: forceRefresh && state.categories.isNotEmpty,
        isFeaturedResolved: forceRefresh && state.featured.isNotEmpty,
        isPopularResolved: forceRefresh && state.popular.isNotEmpty,
        isBundlesResolved: forceRefresh && state.bundles.isNotEmpty,
        isProductsResolved: forceRefresh && state.recommendationPool.isNotEmpty,
        degradedSections: const [],
      ),
    );
    // Each section loads independently so one failing source does not blank the
    // whole page. A section that fails keeps its previous value and the page
    // reports which ones are degraded. Attach the handler as soon as the
    // request starts, before other home sections can yield to the event loop.
    final failures = <String>[];

    Future<T> guard<T>(
      String section,
      Future<T> Function() run,
      T fallback,
    ) async {
      try {
        return await run();
      } catch (error, stackTrace) {
        if (!failures.contains(section)) failures.add(section);
        addError(error, stackTrace);
        if (!isClosed && generation == _loadGeneration) {
          emit(state.copyWith(degradedSections: List.of(failures)));
        }
        return fallback;
      }
    }

    Future<T> trackOptional<T>(
      String name,
      Future<T> future,
      T fallback,
    ) async {
      try {
        return await future;
      } catch (error, stackTrace) {
        if (!failures.contains(name)) failures.add(name);
        addError(error, stackTrace);
        if (!isClosed && generation == _loadGeneration) {
          emit(state.copyWith(degradedSections: List.of(failures)));
        }
        return fallback;
      }
    }

    /// One section of the page: cache, then repository, then what was already
    /// on screen. Branch-dependent sections carry the branch in their key so two
    /// branches never share a snapshot.
    Future<T> section<T>(
      String name,
      String key,
      Future<T> Function() fetch,
      T fallback,
    ) => guard(name, () async {
      if (!forceRefresh) {
        final cached = CacheManager().get<T>(key);
        if (cached != null) return cached;
      }
      final fetched = await fetch();
      if (!isClosed && generation == _loadGeneration) {
        CacheManager().set(key, fetched);
      }
      return fetched;
    }, fallback);

    // Restore the public, non-financial catalogue atomically on cold launch.
    // Live repository reads still refresh all current prices and availability.
    if (!forceRefresh && !state.hasLoadedOnce) {
      final snapshot = await _persistentCache.read<HomeCatalogueSnapshot>(
        name: 'home_public',
        scope: scope,
        decode: HomeCatalogueSnapshot.fromJson,
      );
      if (snapshot != null && !isClosed && generation == _loadGeneration) {
        final cached = snapshot.value;
        emit(
          state.copyWith(
            banners: cached.banners,
            categories: cached.categories.toList()
              ..sort(compareCategoriesByCreatedAt),
            cachedPresentationProducts: cached.products,
            cachedPresentationBundles: cached.bundles,
            hasLoadedOnce: true,
            isLoading: false,
            isBannersResolved: cached.banners.isNotEmpty,
            isCategoriesResolved: cached.categories.isNotEmpty,
            isFeaturedResolved: false,
            isPopularResolved: false,
            isBundlesResolved: false,
            isProductsResolved: false,
          ),
        );
      }
    }

    final cacheBranch = branchId ?? 'base';

    Future<List<FeaturedProduct>> loadFeatured() => section(
      'featured',
      'home_featured_$cacheBranch',
      () => _repository.getFeatured(
        branchId: branchId,
        limit: CatalogLimits.featured,
      ),
      const <FeaturedProduct>[],
    );
    // Also the candidate pool recommendations are ranked from, and the first
    // place bundle components are looked up in, so one query serves three
    // sections instead of three.
    final productsFuture = section(
      'products',
      'home_products_$cacheBranch',
      () => _repository
          .getProducts(branchId: branchId, limit: recommendationPoolSize)
          .timeout(catalogReadTimeout),
      state.recommendationPool,
    );
    // Featured content is separate from the global sales ranking. Both resolve
    // complete priced cards independently of the larger recommendation pool.
    unawaited(
      trackOptional(
        'featured',
        loadFeatured().timeout(catalogReadTimeout),
        const <FeaturedProduct>[],
      ).then((featured) {
        if (isClosed || generation != _loadGeneration) return;
        emit(
          state.copyWith(
            featured: failures.contains('featured')
                ? state.featured
                : _toProducts(featured),
            isFeaturedResolved: true,
          ),
        );
      }),
    );
    unawaited(
      section<List<ProductModel>>(
            'popular',
            'home_popular_sales_v1_$cacheBranch',
            () async {
              // Sales already combine online/POS/other completed orders on the
              // server. The selected branch sets price/availability, not the
              // population whose sales determine popularity.
              final ranking = await _repository.getBestSellers(
                branchId: null,
                limit: CatalogLimits.bestSellers,
              );
              final products = await getProductsByIds(
                _repository,
                ranking.map((row) => row.productId).toList(),
                branchId: selectedBranch,
              );
              final byId = {
                for (final product in products) product.id: product,
              };
              return [
                for (final row in ranking)
                  if (byId[row.productId] case final product?
                      when product.isCatalogActive &&
                          product.isAvailableAtBranch != false &&
                          !product.presentationOnly)
                    product,
              ];
            },
            state.popular,
          )
          .timeout(catalogReadTimeout)
          .then(
            (popular) {
              if (isClosed || generation != _loadGeneration) return;
              emit(state.copyWith(popular: popular, isPopularResolved: true));
            },
            onError: (Object error, StackTrace stack) {
              if (isClosed || generation != _loadGeneration) return;
              addError(error, stack);
              if (!failures.contains('popular')) failures.add('popular');
              emit(
                state.copyWith(
                  isPopularResolved: true,
                  degradedSections: List.of(failures),
                ),
              );
            },
          ),
    );
    // Banners and categories belong to no branch, so their key stays unscoped.
    Future<List<BannerModel>> loadBanners() => section(
      'banners',
      'home_banners_v2',
      _repository.getBanners,
      state.banners,
    );
    final categoriesFuture = section(
      'categories',
      // Version the key so legacy cached order is normalized by the current
      // category display order.
      'home_categories_upload_order_v6',
      () async =>
          (await _repository.getCategories().timeout(catalogReadTimeout))
            ..sort(compareCategoriesByCreatedAt),
      state.categories.toList()..sort(compareCategoriesByCreatedAt),
    );
    unawaited(
      productsFuture.then((products) {
        if (!isClosed && generation == _loadGeneration) {
          emit(
            state.copyWith(
              recommendationPool: products,
              isProductsResolved: true,
            ),
          );
        }
      }),
    );
    unawaited(
      categoriesFuture.then((categories) {
        if (!isClosed && generation == _loadGeneration) {
          emit(
            state.copyWith(categories: categories, isCategoriesResolved: true),
          );
        }
      }),
    );
    Future<List<BundleModel>> loadBundles() => section(
      'bundles',
      'home_bundles_$cacheBranch',
      () => _repository.getBundles(branchId: branchId),
      state.bundles,
    );
    final userId = SupabaseService.isReady && SupabaseService.isSignedIn
        ? SupabaseService.client.auth.currentUser?.id
        : null;
    Future<Map<String, int>> loadPurchaseSignals() => section<Map<String, int>>(
      'purchase_signals',
      'home_purchase_signals_${userId ?? 'guest'}_$cacheBranch',
      () async {
        if (userId == null) return const <String, int>{};
        final purchases = await SupabaseOrdersRepository().listOrders(
          status: OrderStatus.completed,
          limit: 100,
        );
        final purchasedIds = purchases
            .map((line) => line.product.id)
            .where((id) => id.isNotEmpty && !id.startsWith('removed-product-'))
            .toSet()
            .toList(growable: false);
        if (purchasedIds.isEmpty) return const <String, int>{};
        final purchaseFrequency = <String, int>{};
        for (final line in purchases) {
          purchaseFrequency.update(
            line.product.id,
            (count) => count + line.quantity,
            ifAbsent: () => line.quantity,
          );
        }
        final purchasedProducts = await getProductsByIds(
          _repository,
          purchasedIds,
          branchId: branchId,
        );
        final counts = <String, int>{};
        for (final product in purchasedProducts) {
          final category = product.categorySlug.trim();
          if (category.isNotEmpty) {
            final frequency = purchaseFrequency[product.id] ?? 1;
            counts.update(
              category,
              (count) => count + frequency,
              ifAbsent: () => frequency,
            );
          }
        }
        return counts;
      },
      state.purchaseCategoryCounts,
    );

    // Product and category reads are the catalog's essential home sections.
    // Bound both waits so PostgREST connection-pool stalls cannot hold the
    // customer on skeletons forever. Defer other reads until these have been
    // published so optional home services cannot compete with catalog reads.
    if (!state.hasLoadedOnce) {
      final products = await productsFuture;
      final categories = await categoriesFuture;
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(
          categories: categories,
          recommendationPool: products,
          purchaseCategoryCounts: state.purchaseCategoryCounts,
          hasLoadedOnce: true,
          isLoading: false,
          isPersonalBundlesLoading: products.isEmpty && categories.isEmpty
              ? false
              : state.isPersonalBundlesLoading,
          isProductsResolved: true,
          degradedSections: List.of(failures),
        ),
      );
      if (products.isEmpty && categories.isEmpty) {
        final banners = await trackOptional(
          'banners',
          loadBanners().timeout(catalogReadTimeout),
          state.banners,
        );
        if (!isClosed && generation == _loadGeneration) {
          emit(state.copyWith(banners: banners, isBannersResolved: true));
        }
        return;
      }
    }

    final products = await productsFuture;
    final categories = await categoriesFuture;
    if (isClosed || generation != _loadGeneration) return;

    // Publish catalog content before starting recommendation and customer-only
    // reads. Those reads may enrich this page but cannot hold it behind loading.
    final current = state;
    emit(
      state.copyWith(
        categories: categories,
        isCategoriesResolved: true,
        recommendationPool: products,
        isProductsResolved: true,
        // Purchase history is only used to refine recommendations. Keep it out
        // of the critical path so a slow order-history query cannot hold home
        // content behind the loading state.
        purchaseCategoryCounts: state.purchaseCategoryCounts,
        hasLoadedOnce: true,
        isLoading: false,
        // The empty-catalog path skips the personal bundle request entirely.
        isPersonalBundlesLoading: current.isPersonalBundlesLoading,
        // A copy: the list is still being filled by the bundle reads below, and
        // a state must not change after it was emitted.
        degradedSections: List.of(failures),
      ),
    );
    // Even if the essential catalogue is unavailable, resolve public banner
    // metadata independently. Customer-specific and other optional reads add
    // no useful content to a confirmed empty Home and should not be started.
    if (products.isEmpty && categories.isEmpty) {
      final banners = await trackOptional(
        'banners',
        loadBanners().timeout(catalogReadTimeout),
        state.banners,
      );
      if (!isClosed && generation == _loadGeneration) {
        emit(state.copyWith(banners: banners, isBannersResolved: true));
        final current = state;
        unawaited(
          _persistentCache.write<HomeCatalogueSnapshot>(
            name: 'home_public',
            scope: scope,
            value: HomeCatalogueSnapshot(
              banners: current.banners,
              categories: current.categories,
              products: [
                for (final product in current.recommendationPool)
                  HomeProductPresentation.fromProduct(product),
              ],
              bundles: [
                for (final bundle in current.bundles)
                  HomeBundlePresentation.fromBundle(bundle),
              ],
            ),
            encode: (value) => value.toJson(),
            epoch: cacheEpoch,
          ),
        );
      }
      return;
    }

    final bannersFuture = trackOptional(
      'banners',
      loadBanners().timeout(catalogReadTimeout),
      const <BannerModel>[],
    );
    final bundlesFuture = trackOptional(
      'bundles',
      loadBundles().timeout(catalogReadTimeout),
      const <BundleModel>[],
    );
    unawaited(loadPersonalBundles(forceRefresh: forceRefresh));
    final remindersFuture = guard<List<CustomerEventRequest>>(
      'event_reminders',
      () {
        final loader = eventRemindersLoader;
        if (loader != null) return loader();
        if (!SupabaseService.isSignedIn) {
          return Future.value(const <CustomerEventRequest>[]);
        }
        final repository = _reservationRepository ??=
            CustomerReservationRepository();
        return repository.listMyUpcomingEventReminders();
      },
      state.eventReminders,
    );
    final purchaseSignalsFuture = loadPurchaseSignals();
    void publishCacheSnapshot() {
      if (isClosed || generation != _loadGeneration) return;
      final current = state;
      unawaited(
        _persistentCache.write<HomeCatalogueSnapshot>(
          name: 'home_public',
          scope: scope,
          value: HomeCatalogueSnapshot(
            banners: current.banners,
            categories: current.categories,
            products: [
              for (final product in current.recommendationPool)
                HomeProductPresentation.fromProduct(product),
            ],
            bundles: [
              for (final bundle in current.bundles)
                HomeBundlePresentation.fromBundle(bundle),
            ],
          ),
          encode: (value) => value.toJson(),
          epoch: cacheEpoch,
        ),
      );
    }

    unawaited(
      bannersFuture.then((banners) {
        if (isClosed || generation != _loadGeneration) return;
        emit(state.copyWith(banners: banners, isBannersResolved: true));
        publishCacheSnapshot();
      }),
    );
    unawaited(
      bundlesFuture.then((bundles) async {
        if (isClosed || generation != _loadGeneration) return;
        emit(
          state.copyWith(
            bundles: failures.contains('bundles') ? state.bundles : bundles,
            isBundlesResolved: true,
          ),
        );
        final componentIds = <String>{
          for (final bundle in bundles)
            for (final component in bundle.components) component.productId,
        }.toList(growable: false);
        final productsById = <String, ProductModel>{
          for (final product in products) product.id: product,
        };
        final missingIds = componentIds
            .where((id) => !productsById.containsKey(id))
            .toList(growable: false);
        if (missingIds.isNotEmpty) {
          try {
            final missing = await getProductsByIds(
              _repository,
              missingIds,
              branchId: branchId,
            ).timeout(catalogReadTimeout);
            productsById.addAll({
              for (final product in missing) product.id: product,
            });
          } catch (error, stackTrace) {
            if (!failures.contains('bundle_products')) {
              failures.add('bundle_products');
            }
            addError(error, stackTrace);
          }
        }
        if (isClosed || generation != _loadGeneration) return;
        final bundleProducts = <String, ProductModel>{};
        for (final id in componentIds) {
          final product = productsById[id];
          if (product != null) bundleProducts[id] = product;
        }
        emit(state.copyWith(bundleProducts: bundleProducts));
        publishCacheSnapshot();
      }),
    );
    unawaited(
      purchaseSignalsFuture.then((counts) {
        if (!isClosed && generation == _loadGeneration) {
          emit(state.copyWith(purchaseCategoryCounts: counts));
        }
      }),
    );
    unawaited(
      remindersFuture.then((reminders) {
        if (!isClosed && generation == _loadGeneration) {
          emit(state.copyWith(eventReminders: reminders));
        }
      }),
    );
  }

  /// Loads the signed-in customer's bundles and their branch-priced products.
  /// The home section calls this again after authentication or bundle edits.
  Future<void> loadPersonalBundles({bool forceRefresh = false}) {
    if (!SupabaseService.isReady || !SupabaseService.isSignedIn) {
      if (!forceRefresh &&
          !state.isPersonalBundlesLoading &&
          _loadedPersonalBundleUserId == null &&
          _loadedPersonalBundleBranchId == branchId) {
        return Future<void>.value();
      }
      ++_personalBundleGeneration;
      _personalBundleInFlight = null;
      _loadedPersonalBundleUserId = null;
      _loadedPersonalBundleBranchId = branchId;
      emit(
        state.copyWith(
          personalBundles: const [],
          personalBundleProducts: const {},
          isPersonalBundlesLoading: false,
          personalBundlesFailed: false,
        ),
      );
      return Future<void>.value();
    }
    final userId = SupabaseService.client.auth.currentUser?.id;
    if (userId == null) return Future<void>.value();
    if (state.isPersonalBundlesLoading &&
        _loadingPersonalBundleUserId == userId &&
        _loadingPersonalBundleBranchId == branchId &&
        _personalBundleInFlight != null) {
      return _personalBundleInFlight!;
    }
    if (!forceRefresh &&
        _loadedPersonalBundleUserId == userId &&
        _loadedPersonalBundleBranchId == branchId) {
      return Future<void>.value();
    }
    final generation = ++_personalBundleGeneration;
    final bundleBranchId = branchId;
    _loadingPersonalBundleUserId = userId;
    _loadingPersonalBundleBranchId = bundleBranchId;
    emit(
      state.copyWith(
        isPersonalBundlesLoading: true,
        personalBundlesFailed: false,
      ),
    );
    final request = _fetchPersonalBundles(
      generation: generation,
      userId: userId,
      branchId: bundleBranchId,
    );
    _personalBundleInFlight = request;
    return request;
  }

  Future<void> _fetchPersonalBundles({
    required int generation,
    required String userId,
    required String? branchId,
  }) async {
    try {
      final bundles = (await _customerBundleRepository.listMyBundles())
          .where((bundle) => bundle.isActive)
          .toList(growable: false);
      final ids = bundles
          .expand((bundle) => bundle.items.map((item) => item.productId))
          .toSet()
          .toList(growable: false);
      final products = ids.isEmpty
          ? const <ProductModel>[]
          : await _customerBundleProductRepository.getByIds(
              ids,
              branchId: branchId,
            );
      if (isClosed || generation != _personalBundleGeneration) return;
      _loadedPersonalBundleUserId = userId;
      _loadedPersonalBundleBranchId = branchId;
      emit(
        state.copyWith(
          personalBundles: bundles,
          personalBundleProducts: {
            for (final product in products) product.id: product,
          },
          isPersonalBundlesLoading: false,
          personalBundlesFailed: false,
        ),
      );
    } catch (_) {
      if (isClosed || generation != _personalBundleGeneration) return;
      _loadedPersonalBundleUserId = null;
      _loadedPersonalBundleBranchId = null;
      emit(
        state.copyWith(
          personalBundles: const [],
          personalBundleProducts: const {},
          isPersonalBundlesLoading: false,
          personalBundlesFailed: true,
        ),
      );
    } finally {
      if (generation == _personalBundleGeneration) {
        _personalBundleInFlight = null;
      }
    }
  }

  /// Products contained by the loaded bundles.
  ///
  /// The arithmetic lives with the bundles feature so home, the Bundles tab
  /// and the details page all report the same numbers for the same bundle.
  List<ProductModel> productsIn(BundleModel bundle) =>
      pricing.bundleProducts(bundle, state.bundleProducts);

  /// What the bundle contents would cost at their own prices.
  double originalTotalFor(BundleModel bundle) =>
      pricing.bundleOriginalTotal(bundle, state.bundleProducts);

  /// Reloads after the customer picks a different branch.
  ///
  /// Skips the reload when the branch is unchanged, so tapping the active
  /// branch chip does not refire five queries.
  ///
  /// The sections already on screen stay there while the new branch loads,
  /// which is what the catalogue cubits beside this one do. Clearing them first
  /// sent the page back behind a full skeleton on every branch switch.
  Future<void> setBranch(String? branchId) {
    if (branchId == this.branchId) return Future.value();
    this.branchId = branchId;
    return load();
  }

  final _preparedTargets =
      <
        BannerModel,
        ({DateTime expires, Future<BannerModel> result, String? branch})
      >{};

  void prepareTarget(BannerModel banner) {
    if (banner.targetId == null ||
        !(banner.target == BannerTarget.product &&
                banner.targetProduct == null ||
            banner.target == BannerTarget.bundle &&
                banner.targetBundle == null)) {
      return;
    }
    if (_preparedTarget(banner) != null) return;
    final result = _readTarget(banner);
    _preparedTargets[banner] = (
      expires: DateTime.now().add(const Duration(seconds: 30)),
      result: result,
      branch: branchId,
    );
    result.then((resolved) {
      if (resolved.targetProduct == null &&
          resolved.targetBundle == null &&
          _preparedTargets[banner]?.result == result) {
        _preparedTargets.remove(banner);
      }
    });
  }

  Future<BannerModel>? _preparedTarget(BannerModel banner) {
    final entry = _preparedTargets[banner];
    if (entry == null ||
        entry.branch != branchId ||
        !DateTime.now().isBefore(entry.expires)) {
      return null;
    }
    return entry.result;
  }

  Future<BannerModel> resolveTarget(BannerModel banner) =>
      _preparedTarget(banner) ?? _readTarget(banner);

  /// The banner with the row its target points at, ready to be opened.
  ///
  /// A banner row carries the *id* of the product or bundle it is about, while
  /// the page behind that id takes the row itself, so the row is read here for
  /// the banners pressed on home. Category and url banners carry everything
  /// their target needs and cost no query.
  ///
  /// A row that cannot be read - unpublished between the list and the tap, or
  /// the network down - leaves the banner exactly as it came in, and the caller
  /// opens the banner page instead of an empty one.
  Future<BannerModel> _readTarget(BannerModel banner) async {
    final id = banner.targetId;
    if (id == null) return banner;
    try {
      if (banner.target == BannerTarget.product &&
          banner.targetProduct == null) {
        return banner.copyWith(
          targetProduct: await _repository.getById(id, branchId: branchId),
        );
      }
      if (banner.target == BannerTarget.bundle && banner.targetBundle == null) {
        return banner.copyWith(
          targetBundle: await _repository.getBundleById(id),
        );
      }
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
    }
    return banner;
  }

  @override
  Future<void> close() async {
    await _branchBinding.close();
    await super.close();
  }

  /// Featured rows carry the fields a card needs, so no second query is needed
  /// to render the carousel.
  ///
  /// The category name is included because [ProductCard] shows it in the
  /// subtitle slot; passing an empty string here left every "Popular" card with
  /// a blank subtitle even though the products are all categorised.
  static List<ProductModel> _toProducts(List<FeaturedProduct> featured) =>
      featured
          .map(
            (f) => ProductModel(
              id: f.productId,
              name: f.nameEn,
              nameAr: f.nameAr,
              nameEn: f.nameEn,
              categoryAr: f.categoryAr,
              categoryEn: f.categoryEn,
              description: '',
              price: f.effectivePrice,
              // The discount the server applied: it is what tells the card
              // there is a real promotion, so it can show the pre-discount
              // price beside the price.
              oldPrice: f.hasDiscount ? f.regularPrice : null,
              appliedDiscountPercentage: f.hasDiscount
                  ? f.discountPercentage
                  : null,
              image: f.imageUrl ?? '',
              isFeatured: f.source == 'manual',
            ),
          )
          .toList();
}
