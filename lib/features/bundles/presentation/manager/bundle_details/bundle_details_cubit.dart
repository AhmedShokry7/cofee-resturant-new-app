import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/bundles/data/bundle_pricing.dart'
    as pricing;
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/batch_product_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';

part 'bundle_details_state.dart';

/// Resolves one bundle's contents and price breakdown from the repository.
///
/// The old details page called global bundle helpers that read the compiled
/// menu, so a bundle whose product had been renamed, repriced or deleted still
/// rendered the stale compiled row.
class BundleDetailsCubit extends Cubit<BundleDetailsState> {
  BundleDetailsCubit({
    required this._repository,
    required this.bundle,
    this.branchId,
  }) : super(BundleDetailsState(bundle: bundle)) {
    load();
  }

  final CatalogRepository _repository;
  final BundleModel bundle;
  String? branchId;
  int _loadGeneration = 0;
  Future<void>? _loadInFlight;
  String? _loadInFlightScope;

  Future<void> load() {
    if (isClosed) return Future<void>.value();
    final branch = branchId;
    final scope = '${branch ?? 'base'}|${bundle.id}';
    final pending = _loadInFlight;
    if (pending != null && _loadInFlightScope == scope) return pending;
    final generation = ++_loadGeneration;
    late final Future<void> request;
    request = _load(branch: branch, generation: generation).whenComplete(() {
      if (identical(_loadInFlight, request)) {
        _loadInFlight = null;
        _loadInFlightScope = null;
      }
    });
    _loadInFlight = request;
    _loadInFlightScope = scope;
    return request;
  }

  Future<void> _load({required String? branch, required int generation}) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      // Resolve only this bundle's products through the bulk endpoint instead
      // of loading the full 200-product menu before showing the detail page.
      final products = await getProductsByIds(
        _repository,
        bundle.productIds,
        branchId: branch,
      );
      final productsById = {for (final p in products) p.id: p};
      if (isClosed || generation != _loadGeneration) return;
      final members = pricing.bundleProducts(bundle, productsById);
      emit(
        state.copyWith(
          products: members,
          productsById: productsById,
          isLoading: false,
        ),
      );
      // Second emit: the carousel is decorative, so it arrives after the
      // price breakdown is already on screen rather than delaying it.
      await _loadPairs(members, branch: branch, generation: generation);
    } catch (error, stackTrace) {
      if (isClosed || generation != _loadGeneration) return;
      emit(state.copyWith(isLoading: false, error: S.bundleLoadFailed));
      addError(error, stackTrace);
    }
  }

  Future<void> setBranch(String? branchId) {
    if (branchId == this.branchId) return Future.value();
    this.branchId = branchId;
    emit(
      state.copyWith(
        products: const [],
        productsById: const {},
        pairs: const [],
        isLoading: true,
        clearError: true,
      ),
    );
    return load();
  }

  /// "Goes well with" neighbours: what else the bundle's own category offers.
  ///
  /// The bundle row carries no admin-defined pairing, so the category of the
  /// first component is the only relation available, and one bounded page of
  /// it is enough — the whole menu would rebuild the page the bulk read
  /// deliberately avoided.
  Future<void> _loadPairs(
    List<ProductModel> members, {
    required String? branch,
    required int generation,
  }) async {
    if (members.isEmpty) return;
    final hero = members.first;
    final categoryKey = hero.categoryId?.isNotEmpty == true
        ? hero.categoryId!
        : hero.category.trim();
    if (categoryKey.isEmpty) return;
    try {
      final rows = await _repository.getProducts(
        branchId: branch,
        categoryId: categoryKey,
        limit: 10,
      );
      if (isClosed || generation != _loadGeneration) return;
      final memberIds = bundle.productIds.toSet();
      emit(
        state.copyWith(
          pairs: rows.where((p) => !memberIds.contains(p.id)).take(5).toList(),
        ),
      );
    } catch (_) {
      // Decorative section; a failure must not touch page state.
    }
  }

  double originalTotalFor() =>
      pricing.bundleOriginalTotal(bundle, state.productsById);

  double effectivePriceFor() =>
      pricing.bundleEffectivePrice(bundle, state.productsById);

  double savingsFor() => pricing.bundleSavings(bundle, state.productsById);

  Map<String, double> sharesFor() =>
      pricing.bundleShares(bundle, state.productsById);
}
