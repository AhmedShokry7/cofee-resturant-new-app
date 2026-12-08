import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';

import 'support/mock_product_repository.dart';

import 'package:new_coffee/features/search/presentation/manager/search/search_cubit.dart';

/// Search page states: idle prompt before searching, results after a hit,
/// "no results" after a miss, and back to idle when the field is cleared.
void main() {
  SearchCubit create() =>
      SearchCubit(catalogRepository: MockProductRepository(), branchId: null);

  Future<SearchState> searched(SearchCubit cubit) =>
      cubit.stream.firstWhere((s) => s.hasSearched && !s.isLoading);

  test('opening search shows the idle prompt, not "no results"', () {
    final cubit = create();
    expect(cubit.state.hasSearched, isFalse);
    expect(cubit.state.isEmptyResult, isFalse);
    expect(cubit.state.results, isEmpty);
    cubit.close();
  });

  test('searching finds matches and marks the page searched', () async {
    final cubit = create();
    cubit.search('latte');
    final state = await searched(cubit);
    expect(state.hasSearched, isTrue);
    expect(state.results, isNotEmpty);
    expect(state.isEmptyResult, isFalse);
    await cubit.close();
  });

  test('a miss reports an empty result, not an idle page', () async {
    final cubit = create();
    cubit.search('zzz-no-such-drink');
    final state = await searched(cubit);
    expect(state.hasSearched, isTrue);
    expect(state.results, isEmpty);
    expect(state.isEmptyResult, isTrue);
    expect(state.error, isNull);
    await cubit.close();
  });

  test(
    'search failure state does not expose repository exception text',
    () async {
      final cubit = SearchCubit(
        catalogRepository: _ThrowingSearchRepository(),
        branchId: null,
      );
      final failed = cubit.stream.firstWhere((state) => state.error != null);
      cubit.search('sentinel-private-postgres-detail');

      final state = await failed;
      expect(state.error, isNot(contains('sentinel-private-postgres-detail')));
      expect(state.error, S.searchFailed);
      await cubit.close();
    },
  );

  test('clearing the field returns to the idle prompt', () async {
    final cubit = create();
    cubit.search('latte');
    await searched(cubit);

    cubit.search('');
    // The reset is synchronous: no round trip, no stale results.
    expect(cubit.state.hasSearched, isFalse);
    expect(cubit.state.results, isEmpty);
    expect(cubit.state.isEmptyResult, isFalse);
    await cubit.close();
  });
}

class _ThrowingSearchRepository extends MockProductRepository {
  @override
  Future<List<ProductModel>> search(
    String query, {
    String? branchId,
    String? categoryId,
    double? minPrice,
    double? maxPrice,
    String sort = 'relevance',
    int limit = CatalogLimits.search,
    int offset = 0,
  }) async {
    throw StateError('sentinel-private-postgres-detail');
  }
}
