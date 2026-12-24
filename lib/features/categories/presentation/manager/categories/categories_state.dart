part of 'categories_cubit.dart';

@immutable
class CategoriesState {
  const CategoriesState({
    this.categories = const [],
    this.products = const [],
    this.bundles = const [],
    this.index = 0,
    this.isLoading = true,
    this.isStale = false,
    this.error,
  });

  final List<CategoryModel> categories;

  /// Products for every category, loaded once. Filtering per tab is cheaper
  /// than one query per tab, and tabs are switched constantly.
  final List<ProductModel> products;

  final List<BundleModel> bundles;

  final int index;

  final bool isLoading;
  final bool isStale;
  final String? error;

  bool get isEmpty => !isLoading && categories.isEmpty;

  /// Whether the stale-data notice should be on screen.
  ///
  /// [isStale] alone is true for the whole duration of every normal
  /// refresh (cached labels are published stale while the live read runs,
  /// and a cache miss marks the empty state stale too), so keying the
  /// notice off it alone showed an "out of date" alarm on every cold
  /// start even when the refresh then succeeded moments later. The notice
  /// is only truthful once a refresh has finished and failed: not loading,
  /// with an error to retry from.
  bool get showStaleNotice => isStale && !isLoading && error != null;

  CategoriesState copyWith({
    List<CategoryModel>? categories,
    List<ProductModel>? products,
    List<BundleModel>? bundles,
    int? index,
    bool? isLoading,
    bool? isStale,
    String? error,
    bool clearError = false,
  }) => CategoriesState(
    categories: categories ?? this.categories,
    products: products ?? this.products,
    bundles: bundles ?? this.bundles,
    index: index ?? this.index,
    isLoading: isLoading ?? this.isLoading,
    isStale: isStale ?? this.isStale,
    error: clearError ? null : (error ?? this.error),
  );
}
