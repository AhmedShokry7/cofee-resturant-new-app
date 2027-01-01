import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:async';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_category.dart';
import 'package:admin_app/core/models/admin_product.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/core/catalog/admin_catalog_snapshot.dart';
import 'package:admin_app/core/catalog/admin_product_exception.dart';
import 'package:admin_app/core/catalog/catalog_data.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/features/catalog/di/catalog_dependencies.dart';
import 'package:admin_app/features/catalog/domain/usecases/add_product_image.dart';
import 'package:admin_app/features/catalog/domain/usecases/apply_product_image_settings.dart';
import 'package:admin_app/features/catalog/domain/usecases/create_category.dart';
import 'package:admin_app/features/catalog/domain/usecases/delete_product.dart';
import 'package:admin_app/features/catalog/domain/usecases/delete_product_image.dart';
import 'package:admin_app/features/catalog/domain/usecases/load_branch_product_pricing.dart';
import 'package:admin_app/features/catalog/domain/usecases/load_branches.dart';
import 'package:admin_app/features/catalog/domain/usecases/load_catalog.dart';
import 'package:admin_app/features/catalog/domain/usecases/load_product_images.dart';
import 'package:admin_app/features/catalog/domain/usecases/replace_product_image_with_file.dart';
import 'package:admin_app/features/catalog/domain/usecases/save_branch_product_discount.dart';
import 'package:admin_app/features/catalog/domain/usecases/save_product.dart';
import 'package:admin_app/features/catalog/domain/usecases/set_featured.dart';
import 'package:admin_app/features/catalog/domain/usecases/set_primary_product_image.dart';
import 'package:admin_app/features/catalog/domain/usecases/update_product_image.dart';
import 'package:admin_app/features/catalog/domain/usecases/update_product_image_settings.dart';
import 'package:admin_app/features/catalog/domain/usecases/upload_product_image.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_product_state.dart';

/// The products the dashboard edits.
///
/// Every change of the catalogue goes through this cubit, so the widgets only
/// read the state and ask for an action.
class AdminProductCubit extends Cubit<AdminProductState> {
  factory AdminProductCubit({
    CatalogData? repository,
    Duration? searchDebounce,
    PostgresChangesFeed? liveFeed,
  }) => AdminProductCubit._withUseCases(
    repository ?? CatalogDependencies.catalog,
    searchDebounce ?? const Duration(milliseconds: 350),
    liveFeed ?? CatalogDependencies.newLiveFeed(),
  );

  /// How long typing may continue before the search reaches the database.
  ///
  /// Without it every letter fires a query of its own and the catalogue page
  /// stutters while the requests pile up behind each other.
  final Duration searchDebounce;

  Timer? _searchTimer;
  int? _searchGeneration;
  int _catalogGeneration = 0;
  final PostgresChangesFeed? _liveFeed;
  bool _liveStarted = false;
  bool _isShown = true;

  AdminProductCubit._withUseCases(
    CatalogData repository,
    this.searchDebounce,
    this._liveFeed,
  ) : _loadCatalog = LoadCatalogUseCase(repository),
      _saveProduct = SaveProductUseCase(repository),
      _deleteProduct = DeleteProductUseCase(repository),
      _createCategory = CreateCategoryUseCase(repository),
      _setFeatured = SetFeaturedUseCase(repository),
      _loadProductImages = LoadProductImagesUseCase(repository),
      _addProductImage = AddProductImageUseCase(repository),
      _uploadProductImage = UploadProductImageUseCase(repository),
      _updateProductImage = UpdateProductImageUseCase(repository),
      _replaceProductImageWithFile = ReplaceProductImageWithFileUseCase(
        repository,
      ),
      _updateProductImageSettings = UpdateProductImageSettingsUseCase(
        repository,
      ),
      _applyProductImageSettings = ApplyProductImageSettingsUseCase(repository),
      _deleteProductImage = DeleteProductImageUseCase(repository),
      _setPrimaryProductImage = SetPrimaryProductImageUseCase(repository),
      _loadBranches = LoadBranchesUseCase(repository),
      _loadBranchProductPricing = LoadBranchProductPricingUseCase(repository),
      _saveBranchProductDiscount = SaveBranchProductDiscountUseCase(repository),
      super(const AdminProductState());

  final LoadCatalogUseCase _loadCatalog;
  final SaveProductUseCase _saveProduct;
  final DeleteProductUseCase _deleteProduct;
  final CreateCategoryUseCase _createCategory;
  final SetFeaturedUseCase _setFeatured;
  final LoadProductImagesUseCase _loadProductImages;
  final AddProductImageUseCase _addProductImage;
  final UploadProductImageUseCase _uploadProductImage;
  final UpdateProductImageUseCase _updateProductImage;
  final ReplaceProductImageWithFileUseCase _replaceProductImageWithFile;
  final UpdateProductImageSettingsUseCase _updateProductImageSettings;
  final ApplyProductImageSettingsUseCase _applyProductImageSettings;
  final DeleteProductImageUseCase _deleteProductImage;
  final SetPrimaryProductImageUseCase _setPrimaryProductImage;
  final LoadBranchesUseCase _loadBranches;
  final LoadBranchProductPricingUseCase _loadBranchProductPricing;
  final SaveBranchProductDiscountUseCase _saveBranchProductDiscount;

  /// Exposes a read of the catalogue for workflows that need every matching row,
  /// such as import and export, without changing the paged state of the page.
  Future<AdminCatalogSnapshot> loadCatalogSnapshot({
    String? branchId,
    int? limit,
    int offset = 0,
    String? search,
  }) {
    return _loadCatalog(
      branchId: branchId,
      limit: limit,
      offset: offset,
      search: search,
    );
  }

  /// How many products one page holds.
  static const int pageSize = 20;

  void startLiveUpdates() {
    if (isClosed || _liveStarted) return;
    _liveStarted = true;
    _liveFeed?.start(() {
      if (isClosed || !_isShown) return;
      unawaited(refresh());
    });
  }

  void stopLiveUpdates() {
    if (!_liveStarted) return;
    _liveStarted = false;
    unawaited(_liveFeed?.dispose());
  }

  /// Reconcile the retained page when it becomes visible again.
  void setShown(bool shown) {
    if (isClosed || shown == _isShown) return;
    _isShown = shown;
    if (shown) {
      startLiveUpdates();
      unawaited(refresh());
    } else {
      stopLiveUpdates();
    }
  }

  Future<void> refresh() => load(search: state.search);

  /// Loads the first page of the catalogue of the branch the dashboard
  /// reviews.
  Future<void> load({String search = ''}) async {
    if (isClosed) return;
    final generation = ++_catalogGeneration;
    // A typed search that never ran must not land after this load and
    // overwrite the page the caller asked for.
    _searchTimer?.cancel();
    emit(
      state.copyWith(
        status: AdminProductStatus.loading,
        clearLoadingMore: true,
        clearError: true,
      ),
    );
    try {
      final snapshot = await _loadCatalog(limit: pageSize, search: search);
      if (isClosed || generation != _catalogGeneration) return;
      emit(
        state.copyWith(
          status: AdminProductStatus.ready,
          products: snapshot.products,
          categories: snapshot.categories.toList()
            ..sort(compareAdminCategoriesByOrder),
          branchId: snapshot.branchId,
          total: snapshot.total,
          loadedCount: snapshot.products.length,
          selectedIds: const <String>{},
          search: search,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _catalogGeneration) return;
      emit(
        state.copyWith(
          status: AdminProductStatus.failure,
          errorMessage: _messageFor(error),
        ),
      );
    }
  }

  /// Loads the next page of the catalogue.
  ///
  /// The page is asked for only when the admin reaches the end of the list,
  /// so the catalogue never arrives in one piece.
  Future<void> loadMore() async {
    if (isClosed) return;
    if (state.isLoadingMore || !state.hasMore) return;
    if (state.status == AdminProductStatus.loading) return;

    final generation = _catalogGeneration;
    final offset = state.loadedCount;
    final search = state.search;
    emit(state.copyWith(isLoadingMore: true));
    try {
      final snapshot = await _loadCatalog(
        limit: pageSize,
        offset: offset,
        search: search,
      );
      if (isClosed || generation != _catalogGeneration) return;
      emit(
        state.copyWith(
          products: <AdminProduct>[...state.products, ...snapshot.products],
          categories: snapshot.categories.toList()
            ..sort(compareAdminCategoriesByOrder),
          total: snapshot.total,
          loadedCount: state.loadedCount + snapshot.products.length,
          clearLoadingMore: true,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _catalogGeneration) return;
      emit(
        state.copyWith(
          clearLoadingMore: true,
          errorMessage: _writeMessage(error),
        ),
      );
    }
  }

  /// Looks for the products that carry the word of the admin.
  ///
  /// The search runs on the database, so it also reaches the products that
  /// are not on the page yet. Typing waits [searchDebounce] first: one query
  /// per word, not one per letter.
  Future<void> search(String query) async {
    if (isClosed) return;
    final term = query.trim();
    if (term == state.search && state.status == AdminProductStatus.ready) {
      if (_searchGeneration == _catalogGeneration) {
        _searchTimer?.cancel();
        _catalogGeneration++;
      }
      return;
    }

    final generation = ++_catalogGeneration;
    _searchGeneration = generation;
    emit(state.copyWith(clearLoadingMore: true, clearError: true));
    _searchTimer?.cancel();
    if (term.isEmpty) {
      await _fetchSearch(term, generation);
      return;
    }
    _searchTimer = Timer(searchDebounce, () => _fetchSearch(term, generation));
  }

  Future<void> _fetchSearch(String term, int generation) async {
    try {
      final snapshot = await _loadCatalog(limit: pageSize, search: term);
      if (isClosed || generation != _catalogGeneration) return;
      emit(
        state.copyWith(
          status: AdminProductStatus.ready,
          products: snapshot.products,
          categories: snapshot.categories.toList()
            ..sort(compareAdminCategoriesByOrder),
          branchId: snapshot.branchId,
          total: snapshot.total,
          loadedCount: snapshot.products.length,
          selectedIds: const <String>{},
          search: term,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _catalogGeneration) return;
      emit(state.copyWith(errorMessage: _writeMessage(error)));
    } finally {
      if (_searchGeneration == generation) _searchGeneration = null;
    }
  }

  /// Writes the product the admin edited. A draft becomes a new row.
  Future<void> saveProduct(AdminProduct product) async {
    if (isClosed) return;
    emit(state.copyWith(savingProductId: product.id, clearError: true));
    try {
      final saved = await _saveProduct(product, branchId: state.branchId);
      if (isClosed) return;
      final products = <AdminProduct>[...state.products];
      final index = products.indexWhere((entry) => entry.id == product.id);
      if (index >= 0) {
        products[index] = saved;
      } else {
        products.add(saved);
      }
      emit(
        state.copyWith(
          products: products,
          // A draft that is written becomes a row of the database.
          total: product.isDraft ? state.total + 1 : state.total,
          loadedCount: product.isDraft
              ? state.loadedCount + 1
              : state.loadedCount,
          clearSaving: true,
          clearError: true,
          notice: product.isDraft ? S.productWasAdded : S.saved,
        ),
      );
    } catch (error) {
      if (isClosed) rethrow;
      emit(
        state.copyWith(clearSaving: true, errorMessage: _writeMessage(error)),
      );
      rethrow;
    }
  }

  /// Removes the product from the catalogue.
  Future<void> deleteProduct(String productId) async {
    if (isClosed) return;
    try {
      await _deleteProduct(productId);
      if (isClosed) return;
      emit(
        state.copyWith(
          products: state.products
              .where((product) => product.id != productId)
              .toList(growable: false),
          selectedIds: state.selectedIds.difference(<String>{productId}),
          total: state.total > 0 ? state.total - 1 : 0,
          loadedCount:
              state.loadedCount > 0 &&
                  state.products.any((product) => product.id == productId)
              ? state.loadedCount - 1
              : state.loadedCount,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(errorMessage: _writeMessage(error)));
    }
  }

  /// Creates a category and hands it back, so the card can select it.
  Future<AdminCategory?> createCategory({
    required String nameAr,
    required String nameEn,
    String? descriptionAr,
    String? descriptionEn,
  }) async {
    if (isClosed) return null;
    try {
      final category = await _createCategory(
        nameAr: nameAr,
        nameEn: nameEn,
        descriptionAr: descriptionAr,
        descriptionEn: descriptionEn,
      );
      if (isClosed) return category;
      emit(
        state.copyWith(
          categories: <AdminCategory>[...state.categories, category]
            ..sort(compareAdminCategoriesByOrder),
          clearError: true,
        ),
      );
      return category;
    } catch (error) {
      if (isClosed) return null;
      emit(state.copyWith(errorMessage: _writeMessage(error)));
      return null;
    }
  }

  /// Marks the product as featured, or clears the mark.
  Future<void> toggleFeatured(AdminProduct product) async {
    if (isClosed) return;
    final next = !product.isFeatured;
    try {
      await _setFeatured(product.id, next);
      if (isClosed) return;
      emit(
        state.copyWith(
          products: _replace(product.copyWith(isFeatured: next)),
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(errorMessage: _writeMessage(error)));
    }
  }

  /// Picks the product for a bulk action, or drops it from the selection.
  void toggleSelection(String productId) {
    if (isClosed) return;
    if (state.products.any(
      (product) => product.id == productId && product.isDraft,
    )) {
      return;
    }
    final selected = <String>{...state.selectedIds};
    if (!selected.remove(productId)) selected.add(productId);
    emit(state.copyWith(selectedIds: selected));
  }

  /// Drops every product from the selection.
  void clearSelection() {
    if (isClosed) return;
    emit(state.copyWith(selectedIds: const <String>{}));
  }

  /// Selects every product matching the current search, including products
  /// that are not loaded into the visible pages yet.
  Future<void> selectAllProducts() async {
    if (isClosed ||
        state.isSelectingAll ||
        state.isDeletingSelected ||
        state.total == 0) {
      return;
    }

    final search = state.search;
    final selected = <String>{...state.selectedIds};
    selected.addAll(
      state.products
          .where((product) => !product.isDraft)
          .map((product) => product.id),
    );
    var offset = state.loadedCount;
    var total = state.total;
    emit(state.copyWith(isSelectingAll: true, clearError: true));

    try {
      while (offset < total) {
        final snapshot = await _loadCatalog(
          limit: pageSize,
          offset: offset,
          search: search,
        );
        if (isClosed) return;
        total = snapshot.total;
        if (snapshot.products.isEmpty) break;
        selected.addAll(
          snapshot.products
              .where((product) => !product.isDraft)
              .map((product) => product.id),
        );
        offset += snapshot.products.length;
      }
      if (offset < total) {
        throw AdminProductException(S.notAllProductsLoaded);
      }
      emit(
        state.copyWith(
          selectedIds: selected,
          clearSelectingAll: true,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          clearSelectingAll: true,
          errorMessage: _writeMessage(error),
        ),
      );
    }
  }

  /// Deletes selected products one by one, keeping failed IDs selected so
  /// they can be retried without repeating successful deletions.
  Future<void> deleteSelectedProducts() async {
    if (isClosed || state.isDeletingSelected || state.selectedIds.isEmpty) {
      return;
    }

    final requested = <String>{...state.selectedIds};
    final deleted = <String>{};
    var failures = 0;
    emit(state.copyWith(isDeletingSelected: true, clearError: true));

    for (final productId in requested) {
      if (isClosed) return;
      try {
        await _deleteProduct(productId);
        deleted.add(productId);
        if (isClosed) return;
        final current = state;
        final removedFromLoaded = current.products
            .where((product) => product.id == productId)
            .length;
        emit(
          current.copyWith(
            products: current.products
                .where((product) => product.id != productId)
                .toList(growable: false),
            selectedIds: current.selectedIds.difference(<String>{productId}),
            total: (current.total - 1).clamp(0, current.total),
            loadedCount: (current.loadedCount - removedFromLoaded).clamp(
              0,
              current.loadedCount,
            ),
            isDeletingSelected: true,
          ),
        );
      } catch (_) {
        if (isClosed) return;
        failures++;
      }
    }

    if (isClosed) return;
    final current = state;
    emit(
      current.copyWith(
        clearDeletingSelected: true,
        clearError: failures == 0,
        notice: failures == 0 ? S.productsDeleted(deleted.length) : null,
        errorMessage: failures == 0 ? null : S.productsDeletePartial(failures),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // The pictures of a product.
  // ---------------------------------------------------------------------------

  /// The pictures of a product, in the order they are shown.
  Future<List<AdminProductImage>> loadProductImages(
    String productId, {
    String? fallbackImageUrl,
  }) {
    return _loadProductImages(productId, fallbackImageUrl: fallbackImageUrl);
  }

  /// Adds a picture to a product and keeps the card in step with it.
  Future<List<AdminProductImage>> addProductImage({
    required String productId,
    required String imageUrl,
  }) async {
    final images = await _addProductImage(
      productId: productId,
      imageUrl: imageUrl,
    );
    _refreshProductImage(productId, images);
    return images;
  }

  /// Adds a picture to a product from a file of the device or from a link.
  ///
  /// [onPhase] tells the gallery which step of the write is running.
  Future<List<AdminProductImage>> addProductImageFrom({
    required String productId,
    required ProductImageSource source,
    void Function(AdminImageUploadPhase phase)? onPhase,
  }) async {
    final images = source.isLink
        ? await _addProductImage(productId: productId, imageUrl: source.url!)
        : await _uploadProductImage(
            productId: productId,
            bytes: source.bytes!,
            fileName: source.fileName!,
            contentType: source.contentType!,
            onPhase: onPhase,
          );
    _refreshProductImage(productId, images);
    return images;
  }

  /// Replaces a picture of a product from a file of the device or a link.
  Future<List<AdminProductImage>> replaceProductImageFrom({
    required AdminProductImage image,
    required ProductImageSource source,
    BoxFit? fit,
    Alignment? alignment,
    void Function(AdminImageUploadPhase phase)? onPhase,
  }) async {
    final images = source.isLink
        ? await _updateProductImage(
            image: image,
            imageUrl: source.url!,
            fit: fit,
            alignment: alignment,
          )
        : await _replaceProductImageWithFile(
            image: image,
            bytes: source.bytes!,
            fileName: source.fileName!,
            contentType: source.contentType!,
            fit: fit,
            alignment: alignment,
            onPhase: onPhase,
          );
    _refreshProductImage(image.productId, images);
    return images;
  }

  /// Changes the display settings of one picture.
  ///
  /// The file of the picture is not touched.
  Future<List<AdminProductImage>> updateProductImageSettings({
    required AdminProductImage image,
    BoxFit? fit,
    Alignment? alignment,
  }) async {
    final images = await _updateProductImageSettings(
      image: image,
      fit: fit,
      alignment: alignment,
    );
    _refreshProductImage(image.productId, images);
    return images;
  }

  /// Changes the display settings of every picture of a product.
  Future<List<AdminProductImage>> applyProductImageSettings({
    required String productId,
    BoxFit? fit,
    Alignment? alignment,
  }) async {
    final images = await _applyProductImageSettings(
      productId: productId,
      fit: fit,
      alignment: alignment,
    );
    _refreshProductImage(productId, images);
    return images;
  }

  /// Points a picture at another url.
  Future<List<AdminProductImage>> updateProductImage({
    required AdminProductImage image,
    required String imageUrl,
  }) async {
    final images = await _updateProductImage(image: image, imageUrl: imageUrl);
    _refreshProductImage(image.productId, images);
    return images;
  }

  /// Removes a picture of a product.
  Future<List<AdminProductImage>> deleteProductImage(
    AdminProductImage image,
  ) async {
    final images = await _deleteProductImage(image);
    _refreshProductImage(image.productId, images);
    return images;
  }

  /// Makes a picture the primary one of its product.
  Future<List<AdminProductImage>> setPrimaryProductImage(
    AdminProductImage image,
  ) async {
    final images = await _setPrimaryProductImage(image);
    _refreshProductImage(image.productId, images);
    return images;
  }

  /// Shows the primary picture of the product on its card.
  void _refreshProductImage(String productId, List<AdminProductImage> images) {
    if (isClosed) return;
    AdminProductImage? primary;
    for (final image in images) {
      if (image.isPrimary) {
        primary = image;
        break;
      }
    }
    primary ??= images.isEmpty ? null : images.first;

    final products = state.products
        .map(
          (product) => product.id == productId
              ? product.copyWith(
                  imageUrl: primary?.imageUrl,
                  clearImageUrl: primary == null,
                  imageFit: primary?.fit ?? BoxFit.fill,
                  imageAlignment: primary?.alignment ?? Alignment.center,
                )
              : product,
        )
        .toList(growable: false);
    emit(state.copyWith(products: products));
  }

  /// Drops the message that told the admin the last action worked.
  void clearNotice() {
    if (isClosed) return;
    emit(state.copyWith(clearNotice: true));
  }

  /// Drops the message that told the admin the last action failed.
  void clearError() {
    if (isClosed) return;
    if (state.errorMessage == null) return;
    emit(state.copyWith(clearError: true));
  }

  List<AdminProduct> _replace(AdminProduct product) {
    return state.products
        .map((entry) => entry.id == product.id ? product : entry)
        .toList(growable: false);
  }

  String _messageFor(Object error) {
    if (error is AdminProductException) return error.message;
    if (error is PostgrestException) return S.catalogueUnreachable;
    if (error is StateError) {
      return S.supabaseNotConfigured;
    }
    return S.catalogueUnreachable;
  }

  /// Turns the words of the database into a message the admin understands.
  Future<List<Map<String, dynamic>>> loadBranches() => _loadBranches();

  Future<List<Map<String, dynamic>>> loadBranchProductPricing(
    String productId,
  ) => _loadBranchProductPricing(productId);

  Future<void> saveBranchProductDiscount({
    required String branchId,
    required String productId,
    double? discountPercentage,
    DateTime? discountStartsAt,
    DateTime? discountEndsAt,
    required bool useGeneralDiscount,
  }) => _saveBranchProductDiscount(
    branchId: branchId,
    productId: productId,
    discountPercentage: discountPercentage,
    discountStartsAt: discountStartsAt,
    discountEndsAt: discountEndsAt,
    useGeneralDiscount: useGeneralDiscount,
  );

  String _writeMessage(Object error) {
    if (error is AdminProductException) return error.message;
    final text = error is PostgrestException ? error.message : '$error';
    final lower = text.toLowerCase();
    if (lower.contains('arabic name')) return S.productNeedsName;
    if (lower.contains('unknown category')) return S.productNeedsCategory;
    if (lower.contains('compare price')) return S.compareAtMustBeHigher;
    if (lower.contains('permission')) return S.couldNotSaveProduct;
    return S.couldNotSaveProduct;
  }

  @override
  Future<void> close() async {
    _searchTimer?.cancel();
    _catalogGeneration++;
    await _liveFeed?.dispose();
    await super.close();
  }
}
