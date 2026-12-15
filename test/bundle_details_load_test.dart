import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/bundles/presentation/manager/bundle_details/bundle_details_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/shared/utils/cache_manager.dart';

import 'support/mock_product_repository.dart';

void main() {
  setUp(CacheManager().clear);

  test(
    'same-scope loads coalesce and an old branch cannot replace products',
    () async {
      final repository = _ScopedRepository();
      const bundle = BundleModel(
        id: 'bundle-scope',
        productIds: ['component'],
        price: 25,
        components: [BundleComponent(productId: 'component', quantity: 1)],
      );
      final cubit = BundleDetailsCubit(repository: repository, bundle: bundle);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      final sameScope = cubit.load();
      expect(repository.calls, 1);

      final branchLoad = cubit.setBranch('branch-b');
      expect(cubit.state.products, isEmpty);
      expect(repository.calls, 2);
      repository.branchB.complete(_product('branch-b', 20));
      await branchLoad;
      expect(cubit.state.products.single.name, 'branch-b');

      repository.base.complete(_product('base', 10));
      await sameScope;
      expect(cubit.state.products.single.name, 'branch-b');
      expect(cubit.state.products.single.price, 20);
    },
  );
}

ProductModel _product(String name, double price) => ProductModel(
  id: 'component',
  name: name,
  category: '',
  description: '',
  price: price,
  image: '',
);

class _ScopedRepository extends MockProductRepository {
  final base = Completer<ProductModel?>();
  final branchB = Completer<ProductModel?>();
  int calls = 0;

  @override
  Future<ProductModel?> getById(String id, {String? branchId}) {
    calls++;
    return branchId == 'branch-b' ? branchB.future : base.future;
  }
}
