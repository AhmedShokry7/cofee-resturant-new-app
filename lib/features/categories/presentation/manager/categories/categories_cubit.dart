import 'package:flutter/foundation.dart';

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/di/branch_cubit_binding.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/categories_snapshot.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/marketing/data/marketing_event_recorder.dart';
import 'package:new_coffee/shared/utils/persistent_catalogue_cache.dart';

part 'categories_state.dart';

/// Loads the category tabs and the products under the selected one.
///
/// Previously the page called `getCategoriesList()` and `getMenuList()`
/// directly during build, so the tabs were fixed at compile time. It also
/// matched products to categories by display name, which breaks the moment a
/// category is renamed or translated.
///
/// Only category labels are cached per locale and branch. Cached labels are
/// marked stale while the live product and bundle reads run; commercial values
/// always come from Supabase. Only one load runs per scope at a time, and a
/// response from a superseded request is dropped.
class CategoriesCubit extends Cubit<CategoriesState> {
  CategoriesCubit({
    required this._repository,
    this.branchId,
    BranchCubit? branchCubit,
    MarketingEventRecorder? marketingEventRecorder,
    PersistentCatalogueCache? persistentCache,
  }) : _persistentCache = persistentCache ?? PersistentCatalogueCache.shared,
       super(const CategoriesState()) {
    _marketingEvents =
        marketingEventRecorder ?? const SupabaseMarketingEventRecorder();
    if (branchCubit != null) _branchBinding.bind(branchCubit, setBranch);
  }

  bool _loadStarted = false;
  int _loadGeneration = 0;
  Future<void>? _pendingLoad;
  String? _pendingScope;
  final PersistentCatalogueCache _persistentCache;
  final BranchCubitBinding _branchBinding = BranchCubitBinding();

  // Versioned because older snapshots did not persist creation timestamps.
  static const String _cacheName = 'categories_upload_order_v3';

  void ensureLoaded() {
    if (_loadStarted) return;
    _loadStarted = true;
    load();
  }

  final CatalogRepository _repository;
  late final MarketingEventRecorder _marketingEvents;

  /// Branch whose prices and availability apply. Null until the customer picks.
  String? branchId;

  /// The category whose bundles get a dedicated tab.
  static const String bundlesSlug = 'bundles';

  /// Names stored on legacy rows that have no slug, in the language the row
  /// was written in. Not UI strings: the rule must not follow the app language.
  static const Set<String> bundlesNames = {bundlesSlug, 'الباقات'};

  /// Loads the categories, serving the stored snapshot first when one exists.
  ///
  /// Calls for the same scope while a load is running share that load.
  Future<void> load() {
    if (isClosed) return Future.value();
    final scope = _scopeFor(branchId);
    final pending = _pendingLoad;
    if (pending != null && _pendingScope == scope) return pending;
    late final Future<void> future;
    future = _load(branchId, scope).whenComplete(() {
      if (identical(_pendingLoad, future)) {
        _pendingLoad = null;
        _pendingScope = null;
      }
    });
    _pendingLoad = future;
    _pendingScope = scope;
    return future;
  }

  Future<void> _load(String? requestedBranchId, String scope) async {
    final generation = ++_loadGeneration;
    // Captured before any await so a sign-out clear during this load stops the
    // response from being written back to the store.
    final epoch = _persistentCache.epoch;
    final cached = await _readCache(scope);
    if (isClosed || generation != _loadGeneration) return;
    if (cached != null) {
      if (cached.hadLegacyCommercialData) {
        // Rewrite the previous envelope without product prices, discounts, or
        // bundle amounts, including when the device is offline.
        await _persistentCache.write(
          name: _cacheName,
          scope: scope,
          value: cached,
          encode: (value) => value.toJson(),
          epoch: epoch,
        );
        if (isClosed || generation != _loadGeneration) return;
      }
      _publish(cached, isLoading: true, isStale: true);
    } else {
      // A cache miss can mean an entry expired while this Cubit still holds
      // the last successful response. Keep category labels as presentation
      // context, but never carry that response's branch prices or availability
      // through a failed revalidation.
      emit(
        state.copyWith(
          products: const [],
          bundles: const [],
          isLoading: true,
          isStale: true,
          clearError: true,
        ),
      );
    }
    try {
      // All three queries resolve before isLoading drops. Emitting the
      // categories on their own marked the load finished while products and
      // bundles were still in flight, so the page briefly rendered "no
      // products" for a category it had simply not fetched yet.
      final results = await Future.wait([
        _repository.getCategories(),
        _repository.getProducts(branchId: requestedBranchId, limit: 60),
        _repository.getBundles(branchId: requestedBranchId),
      ]);
      final categories = (results[0] as List<CategoryModel>).toList()
        ..sort(compareCategoriesByCreatedAt);
      final products = results[1] as List<ProductModel>;
      final bundles = results[2] as List<BundleModel>;

      if (isClosed || generation != _loadGeneration) return;
      _publishLive(
        categories: categories,
        products: products,
        bundles: bundles,
      );
      unawaited(
        _persistentCache.write(
          name: _cacheName,
          scope: scope,
          value: CategoriesSnapshot(categories: categories),
          encode: (value) => value.toJson(),
          epoch: epoch,
        ),
      );
    } catch (error, stackTrace) {
      if (isClosed || generation != _loadGeneration) return;
      // Stale category labels may remain visible, but cached commercial data
      // is never retained when the server refresh fails.
      emit(state.copyWith(isLoading: false, error: S.couldNotLoadCategories));
      addError(error, stackTrace);
    }
  }

  /// Locale and branch both change which rows the customer sees, so each pair
  /// gets its own stored snapshot. Sign-out clears them all.
  String _scopeFor(String? branch) =>
      '${AppLocale.instance.language.code}|${branch ?? 'base'}';

  Future<CategoriesSnapshot?> _readCache(String scope) async {
    final hit = await _persistentCache.read<CategoriesSnapshot>(
      name: _cacheName,
      scope: scope,
      decode: CategoriesSnapshot.fromJson,
    );
    return hit?.value;
  }

  void _publish(
    CategoriesSnapshot snapshot, {
    required bool isLoading,
    required bool isStale,
  }) {
    // Keep the selected tab valid. The old code did
    // `index.clamp(0, categories.length - 1)`, which throws when the list is
    // empty, and kept rendering a stale tab if the backend returned fewer
    // categories than the hard-coded list had.
    final categories = snapshot.categories.toList()
      ..sort(compareCategoriesByCreatedAt);
    final maxIndex = categories.isEmpty ? 0 : categories.length - 1;
    emit(
      state.copyWith(
        categories: categories,
        products: const [],
        bundles: const [],
        index: state.index.clamp(0, maxIndex),
        isLoading: isLoading,
        isStale: isStale,
        clearError: true,
      ),
    );
  }

  void _publishLive({
    required List<CategoryModel> categories,
    required List<ProductModel> products,
    required List<BundleModel> bundles,
  }) {
    final orderedCategories = categories.toList()
      ..sort(compareCategoriesByCreatedAt);
    final maxIndex = orderedCategories.isEmpty
        ? 0
        : orderedCategories.length - 1;
    emit(
      state.copyWith(
        categories: orderedCategories,
        products: products,
        bundles: bundles,
        index: state.index.clamp(0, maxIndex),
        isLoading: false,
        isStale: false,
        clearError: true,
      ),
    );
  }

  /// Reloads after the customer picks a different branch.
  Future<void> setBranch(String? branchId) {
    if (branchId == this.branchId) return Future.value();
    this.branchId = branchId;
    // Category labels are global, but the product and bundle rows contain
    // branch pricing. Clear those rows before starting the new scope so a
    // branch transition never briefly presents the previous branch's price.
    emit(
      state.copyWith(
        products: const [],
        bundles: const [],
        isLoading: true,
        isStale: true,
        clearError: true,
      ),
    );
    return load();
  }

  @override
  Future<void> close() async {
    await _branchBinding.close();
    await super.close();
  }

  void select(int index) {
    if (index < 0 || index >= state.categories.length) return;
    if (index == state.index) return;
    final category = state.categories[index];
    emit(state.copyWith(index: index));
    unawaited(
      _marketingEvents.record(
        eventType: 'category_viewed',
        branchId: branchId,
        properties: {
          'category_id': category.id,
          'category_slug': category.slug,
        },
      ),
    );
  }

  /// The tab whose row carries [categoryId], or null when no row does.
  ///
  /// The id is tried before the slug: a banner stores the id, and the legacy rows
  /// carry only a slug. Reading the answer instead of moving the selection is
  /// what lets a page opened for one category ignore the shared tab index:
  /// selecting there would also change what the catalogue tab shows when the
  /// customer goes back to it, for a category nobody tapped.
  int? indexOf(String? categoryId) {
    if (categoryId == null || categoryId.isEmpty) return null;
    final byId = state.categories.indexWhere((c) => c.id == categoryId);
    if (byId >= 0) return byId;
    final bySlug = state.categories.indexWhere((c) => c.slug == categoryId);
    return bySlug >= 0 ? bySlug : null;
  }

  /// Selects the category tab matching [categoryId], if it exists.
  void selectCategoryById(String? categoryId) {
    final index = indexOf(categoryId);
    if (index != null) select(index);
  }

  /// Products in the tab at [index].
  ///
  /// Joins on the category id, not the label. A product whose category failed to
  /// resolve keeps a null id and is excluded rather than silently landing in
  /// whichever tab happened to share its display name.
  List<ProductModel> productsAt(int index) {
    final categories = state.categories;
    if (categories.isEmpty) return const [];
    final safeIndex = index.clamp(0, categories.length - 1);
    final id = categories[safeIndex].id;
    if (id == null) return const [];
    return state.products
        .where((p) => p.categoryId == id)
        .toList(growable: false);
  }

  /// True when the tab at [index] should render bundles instead of products.
  ///
  /// The slug is the reliable key. The name fallback covers legacy rows with no
  /// slug and is checked against the two names the row stores, never against
  /// the displayed label: that label is localized, so the rule would change
  /// with the app language, and matching only the English one silently stopped
  /// finding the bundles tab as soon as the app was switched to Arabic.
  bool isBundlesTab(int index) {
    final categories = state.categories;
    if (categories.isEmpty) return false;
    final category = categories[index.clamp(0, categories.length - 1)];
    if (category.slug == bundlesSlug) return true;
    return {category.nameAr, category.nameEn}.any(
      (name) =>
          name != null && bundlesNames.contains(name.trim().toLowerCase()),
    );
  }
}
