import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/di/branch_cubit_binding.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/search/data/model/search_sort.dart';

part 'search_state.dart';

/// Search is ranked in the database, with a warm local catalogue used to show
/// immediate matches while each server query is running.
class SearchCubit extends Cubit<SearchState> {
  SearchCubit({
    required CatalogRepository catalogRepository,
    required this.branchId,
    BranchCubit? branchCubit,
  }) : _catalog = catalogRepository,
       super(
         const SearchState(query: "", sort: SearchSort.relevance, results: []),
       ) {
    if (branchCubit != null) _branchBinding.bind(branchCubit, setBranch);
    loadInitial();
  }

  final CatalogRepository _catalog;
  final BranchCubitBinding _branchBinding = BranchCubitBinding();

  /// Branch whose prices and availability apply to these results.
  final String? branchId;

  /// Overrides [branchId] once the customer picks a different branch.
  String? _branchIdOverride;

  String? get _effectiveBranch => _branchIdOverride ?? branchId;

  /// How long typing must pause before a query is sent.
  ///
  /// Typing fires [search] on every character. Without this pause a six letter
  /// word costs six catalogue queries, and only the last one is ever wanted.
  static const Duration _debounceDelay = Duration(milliseconds: 300);

  /// Pending debounced query, if the customer is still typing.
  Timer? _debounce;

  /// Products loaded when this page opens for instant on-device previews.
  List<ProductModel> _localCatalog = const [];
  int _localCatalogGeneration = 0;

  /// Latest query the customer asked for, including one still waiting on the
  /// debounce.
  ///
  /// [SearchState.query] only advances once [_run] emits, so during the pause it
  /// still holds the previous word. Filter and branch changes read this instead,
  /// so they never re-run a query the customer has already replaced.
  String _latestQuery = '';

  /// Current server page set for the query. Filters and sort are applied to
  /// this loaded set locally so opening the filter sheet does not repeat the
  /// same search request.
  List<ProductModel> _queryResults = const [];
  String? _loadedResultKey;
  DateTime? _queryLoadedAt;
  int _nextOffset = 0;
  bool _hasMoreResults = false;
  final Map<String, Future<List<ProductModel>>> _firstPageInFlight = {};

  /// Monotonic id of the newest search. Only the run holding the latest number
  /// may write state.
  ///
  /// Answers come back out of order: a slow early query must not overwrite a
  /// newer one, and a result for a query the customer has since cleared must
  /// never come back. Clearing the field bumps this too.
  int _searchGeneration = 0;

  Future<void> loadInitial() async {
    // Warm the bounded menu alongside the category list. The idle prompt stays
    // visible until the customer starts typing.
    unawaited(_loadLocalCatalog());
    var categories = state.categories;
    try {
      categories = await _catalog.getCategories();
    } catch (error, stackTrace) {
      // A missing category list must not block searching.
      addError(error, stackTrace);
    }
    if (isClosed) return;
    if (state.hasSearched) {
      emit(_copyState(state, categories: categories));
    } else {
      emit(
        SearchState(
          query: '',
          sort: state.sort,
          results: const [],
          categories: categories,
        ),
      );
    }
  }

  Future<void> _loadLocalCatalog() async {
    final generation = ++_localCatalogGeneration;
    final branch = _effectiveBranch;
    try {
      final products = await _catalog.getProducts(branchId: branch, limit: 100);
      if (isClosed || generation != _localCatalogGeneration) return;
      _localCatalog = products;
      if (_latestQuery.trim().isNotEmpty && state.isLoading) {
        _emitLocalPreview(_latestQuery);
      }
    } catch (error, stackTrace) {
      if (!isClosed && generation == _localCatalogGeneration) {
        addError(error, stackTrace);
      }
      // Server search is still available when the warm catalogue read fails.
    }
  }

  /// Drops a keystroke that is still inside the pause.
  ///
  /// Every other entry point uses this. A filter applied while a word is still
  /// pending would otherwise be undone: the pause would fire afterwards and
  /// re-run the same query with no category and no price range, silently
  /// clearing what the customer just chose.
  void _cancelPendingQuery() {
    _debounce?.cancel();
    _debounce = null;
  }

  /// Clearing the field returns to the idle prompt instead of firing an
  /// empty query whose blank result would read as "no results".
  ///
  /// The reset is synchronous, as it has always been, and it also invalidates
  /// anything still in flight: a pending keystroke is dropped and a query that
  /// already reached the database can no longer put its results back.
  void search(String query) {
    _latestQuery = query;
    _cancelPendingQuery();
    if (query.trim().isEmpty) {
      _searchGeneration++;
      _queryResults = const [];
      _loadedResultKey = null;
      _queryLoadedAt = null;
      _nextOffset = 0;
      _hasMoreResults = false;
      emit(
        SearchState(
          query: '',
          sort: state.sort,
          categories: state.categories,
          results: const [],
        ),
      );
      return;
    }
    // Invalidate the previous response now, before the new debounce elapses.
    _searchGeneration++;
    _emitLocalPreview(query);
    _debounce = Timer(_debounceDelay, () {
      _debounce = null;
      if (isClosed) return;
      _run(query: query);
    });
  }

  void _emitLocalPreview(String query) {
    final normalizedQuery = _normalizeForPreview(query);
    if (normalizedQuery.isEmpty) return;
    final candidates = <String, ProductModel>{
      for (final product in _localCatalog) product.id: product,
      for (final product in _queryResults) product.id: product,
    };
    final matches = <({ProductModel product, int score})>[];
    for (final product in candidates.values) {
      final score = _previewScore(product, normalizedQuery);
      if (score > 0) matches.add((product: product, score: score));
    }
    matches.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.product.name.toLowerCase().compareTo(
        b.product.name.toLowerCase(),
      );
    });

    final current = state;
    emit(
      SearchState(
        query: query,
        sort: current.sort,
        categories: current.categories,
        category: current.category,
        minPrice: current.minPrice,
        maxPrice: current.maxPrice,
        results: _visibleResults(
          [for (final match in matches) match.product],
          category: current.category,
          minPrice: current.minPrice,
          maxPrice: current.maxPrice,
          sort: current.sort,
        ).take(40).toList(growable: false),
        isLoading: true,
        hasSearched: true,
      ),
    );
  }

  static int _previewScore(ProductModel product, String query) {
    final fields = <String>[
      product.nameAr ?? '',
      product.nameEn ?? '',
      product.categoryAr ?? '',
      product.categoryEn ?? '',
      product.descriptionAr ?? '',
      product.descriptionEn ?? '',
      product.name,
      product.category,
      product.description,
      product.slug ?? '',
    ].map(_normalizeForPreview).where((field) => field.isNotEmpty).toList();
    var total = 0;
    for (final word in query.split(' ').where((word) => word.isNotEmpty)) {
      var best = 0;
      for (final field in fields) {
        if (field == word) {
          best = 100;
          continue;
        }
        if (field.startsWith('$word ')) {
          if (best < 90) best = 90;
          continue;
        }
        if (field.contains(word)) {
          if (best < 75) best = 75;
          continue;
        }
        if (word.runes.length < 4) continue;
        for (final candidate in field.split(' ')) {
          if (_oneEditAway(word, candidate)) {
            if (best < 55) best = 55;
            break;
          }
        }
      }
      if (best == 0) return 0;
      total += best;
    }
    return total;
  }

  static String _normalizeForPreview(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[^a-z0-9\u0621-\u064A]+'), ' ')
      .trim();

  /// Covers one missing, extra, substituted or transposed character.
  static bool _oneEditAway(String a, String b) {
    final left = a.runes.toList();
    final right = b.runes.toList();
    if ((left.length - right.length).abs() > 1) return false;
    var i = 0;
    while (i < left.length && i < right.length && left[i] == right[i]) {
      i++;
    }
    if (i == left.length || i == right.length) return true;
    if (left.length == right.length) {
      if (i + 1 < left.length &&
          left[i] == right[i + 1] &&
          left[i + 1] == right[i]) {
        i += 2;
        while (i < left.length && left[i] == right[i]) {
          i++;
        }
        return i == left.length;
      }
      i++;
      return i == left.length;
    }
    if (left.length > right.length) {
      var j = i + 1;
      while (j < left.length && left[j] == right[j - 1]) {
        j++;
      }
      return j == left.length;
    }
    var j = i + 1;
    while (j < right.length && left[j - 1] == right[j]) {
      j++;
    }
    return j == right.length;
  }

  void applyFilters({
    required SearchSort sort,
    String? category,
    double? minPrice,
    double? maxPrice,
  }) {
    _cancelPendingQuery();
    _run(
      query: _latestQuery,
      sort: sort,
      category: category,
      minPrice: minPrice,
      maxPrice: maxPrice,
    );
  }

  void resetFilters() {
    _cancelPendingQuery();
    _run(
      query: _latestQuery,
      sort: SearchSort.relevance,
      category: null,
      minPrice: null,
      maxPrice: null,
    );
  }

  /// Switches the branch the results are priced for, and re-runs the query.
  ///
  /// Deliberately not debounced: a branch change is a deliberate act on a
  /// settled query, and the price and availability of every result just
  /// changed, so it must refresh straight away rather than after a pause. The
  /// pause is dropped rather than left to fire later, because it would re-run
  /// the same query a second time.
  Future<void> setBranch(String? branchId) {
    if (branchId == _effectiveBranch) return Future<void>.value();
    _cancelPendingQuery();
    _branchIdOverride = branchId;
    _queryResults = const [];
    _loadedResultKey = null;
    _queryLoadedAt = null;
    _nextOffset = 0;
    _hasMoreResults = false;
    _localCatalog = const [];
    unawaited(_loadLocalCatalog());
    return _run(query: _latestQuery, clearCurrentResults: true);
  }

  /// Price bounds for the filter sheet, taken from what is actually loaded
  /// instead of scanning the whole catalogue.
  List<double> priceBounds() {
    final prices = state.results.map((p) => p.price).toList()..sort();
    if (prices.isEmpty) return const [0, 0];
    return [prices.first, prices.last];
  }

  /// Fetches the next server page for the current query. The list view calls
  /// this near its end; results already loaded remain visible while it runs.
  Future<void> loadMore() async {
    final current = state;
    if (isClosed ||
        current.isLoading ||
        current.isLoadingMore ||
        !_hasMoreResults ||
        current.query.trim().isEmpty) {
      return;
    }
    final generation = _searchGeneration;
    emit(_copyState(current, isLoadingMore: true));
    try {
      final page = await _catalog.search(
        current.query,
        branchId: _effectiveBranch,
        sort: _serverSort(SearchSort.relevance),
        limit: 100,
        offset: _nextOffset,
      );
      if (isClosed || generation != _searchGeneration) return;
      _nextOffset += page.length;
      _hasMoreResults = page.length == 100;
      _queryResults = [..._queryResults, ...page];
      emit(
        _copyState(
          current,
          results: _visibleResults(
            _queryResults,
            category: current.category,
            minPrice: current.minPrice,
            maxPrice: current.maxPrice,
            sort: current.sort,
          ),
          isLoadingMore: false,
          hasMore: _hasMoreResults,
        ),
      );
    } catch (error, stackTrace) {
      if (isClosed || generation != _searchGeneration) return;
      emit(_copyState(current, isLoadingMore: false, error: S.searchFailed));
      addError(error, stackTrace);
    }
  }

  Future<void> _run({
    required String query,
    SearchSort? sort,
    String? category,
    double? minPrice,
    double? maxPrice,
    List<CategoryModel>? categories,
    bool clearCurrentResults = false,
  }) async {
    final generation = ++_searchGeneration;
    final effectiveSort = sort ?? state.sort;
    emit(
      SearchState(
        query: query,
        sort: effectiveSort,
        categories: categories ?? state.categories,
        category: category,
        minPrice: minPrice,
        maxPrice: maxPrice,
        results: clearCurrentResults ? const [] : state.results,
        isLoading: true,
        hasSearched: true,
      ),
    );

    try {
      final key = [
        _effectiveBranch ?? '',
        query.trim().toLowerCase(),
      ].join('|');
      final loadedAt = _queryLoadedAt;
      final canReuse =
          _loadedResultKey == key &&
          loadedAt != null &&
          DateTime.now().difference(loadedAt) <= const Duration(seconds: 30);
      if (!canReuse) {
        // Keep a branch/query-scoped base page, independent of transient filter
        // and sort choices. Applying another filter can then reuse this page
        // without incorrectly reusing rows the previous server filter removed.
        final page = await _firstPage(key, query, _effectiveBranch);
        if (isClosed || generation != _searchGeneration) return;
        _queryResults = page;
        _nextOffset = page.length;
        _hasMoreResults = page.length == 100;
        _loadedResultKey = key;
        _queryLoadedAt = DateTime.now();
      }
      if (isClosed) return;
      // A newer search owns the state now. This answer is discarded rather than
      // cancelling the request that is already on the wire.
      if (generation != _searchGeneration) return;

      // Keep a local guard as well so preview repositories and cached data
      // still obey the current filter state.
      final results = _visibleResults(
        _queryResults,
        category: category,
        minPrice: minPrice,
        maxPrice: maxPrice,
        sort: effectiveSort,
      );
      if (isClosed) return;
      if (generation != _searchGeneration) return;
      emit(
        SearchState(
          query: query,
          sort: effectiveSort,
          categories: categories ?? state.categories,
          category: category,
          minPrice: minPrice,
          maxPrice: maxPrice,
          results: results,
          hasSearched: true,
          hasMore: _hasMoreResults,
        ),
      );
    } catch (error, stackTrace) {
      if (isClosed) return;
      // Same rule for failures: a stale error must not replace a newer result.
      if (generation != _searchGeneration) return;
      emit(
        SearchState(
          query: query,
          sort: effectiveSort,
          categories: categories ?? state.categories,
          category: category,
          minPrice: minPrice,
          maxPrice: maxPrice,
          // Do not present warm or previous-query rows as if they answered a
          // failed authoritative search.
          results: const [],
          // A failed authoritative search must be visible even when warm
          // previews are available.
          error: S.searchFailed,
          hasSearched: true,
        ),
      );
      addError(error, stackTrace);
    }
  }

  Future<List<ProductModel>> _firstPage(
    String key,
    String query,
    String? branch,
  ) {
    final pending = _firstPageInFlight[key];
    if (pending != null) return pending;
    late final Future<List<ProductModel>> request;
    request = _catalog
        .search(
          query,
          branchId: branch,
          // Filtering/sorting is applied to the bounded loaded pages locally.
          // Fetching an unfiltered first page avoids poisoning the reusable
          // query cache when the customer changes a filter or sort order.
          sort: _serverSort(SearchSort.relevance),
          limit: 100,
          offset: 0,
        )
        .whenComplete(() {
          if (identical(_firstPageInFlight[key], request)) {
            _firstPageInFlight.remove(key);
          }
        });
    _firstPageInFlight[key] = request;
    return request;
  }

  static String _serverSort(SearchSort sort) => switch (sort) {
    SearchSort.priceLowHigh => 'priceLowHigh',
    SearchSort.priceHighLow => 'priceHighLow',
    SearchSort.nameAsc => 'nameAsc',
    SearchSort.relevance => 'relevance',
  };

  static List<ProductModel> _visibleResults(
    List<ProductModel> source, {
    required String? category,
    required double? minPrice,
    required double? maxPrice,
    required SearchSort sort,
  }) {
    final results = source.where((p) {
      if (category != null && p.categoryId != category) return false;
      if (minPrice != null && p.price < minPrice) return false;
      if (maxPrice != null && p.price > maxPrice) return false;
      return true;
    }).toList();
    switch (sort) {
      case SearchSort.priceLowHigh:
        results.sort((a, b) => a.price.compareTo(b.price));
      case SearchSort.priceHighLow:
        results.sort((a, b) => b.price.compareTo(a.price));
      case SearchSort.nameAsc:
        results.sort((a, b) => a.name.compareTo(b.name));
      case SearchSort.relevance:
        break;
    }
    return results;
  }

  SearchState _copyState(
    SearchState source, {
    List<CategoryModel>? categories,
    List<ProductModel>? results,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
  }) => SearchState(
    query: source.query,
    sort: source.sort,
    categories: categories ?? source.categories,
    category: source.category,
    minPrice: source.minPrice,
    maxPrice: source.maxPrice,
    results: results ?? source.results,
    isLoading: source.isLoading,
    isLoadingMore: isLoadingMore ?? source.isLoadingMore,
    hasMore: hasMore ?? source.hasMore,
    error: error,
    hasSearched: source.hasSearched,
  );

  @override
  Future<void> close() async {
    // Nothing may fire after the page is gone.
    _debounce?.cancel();
    _debounce = null;
    _queryResults = const [];
    _localCatalog = const [];
    _localCatalogGeneration++;
    _firstPageInFlight.clear();
    await _branchBinding.close();
    await super.close();
  }
}
