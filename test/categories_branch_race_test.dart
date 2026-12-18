import 'dart:async';

import 'support/memory_catalogue_cache.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/categories/presentation/manager/categories/categories_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';

void main() {
  test(
    'a late response from the previous branch cannot replace current data',
    () async {
      final repository = _OutOfOrderCatalog();
      final cubit = CategoriesCubit(
        repository: repository,
        branchId: 'branch-a',
        persistentCache: memoryCatalogueCache(),
      );
      addTearDown(cubit.close);

      final oldLoad = cubit.load();
      final currentLoad = cubit.setBranch('branch-b');

      repository.branchB.complete(const [_branchBProduct]);
      await currentLoad;
      expect(cubit.state.products.map((product) => product.id), ['branch-b']);

      repository.branchA.complete(const [_branchAProduct]);
      await oldLoad;

      expect(cubit.state.products.map((product) => product.id), ['branch-b']);
      expect(cubit.state.isLoading, isFalse);
    },
  );
}

const _category = CategoryModel(
  id: 'coffee',
  slug: 'coffee',
  nameEn: 'Coffee',
  nameAr: 'قهوة',
  icon: AppIcons.coffee,
);

const _branchAProduct = ProductModel(
  id: 'branch-a',
  name: 'A',
  price: 1,
  image: '',
  categoryId: 'coffee',
);

const _branchBProduct = ProductModel(
  id: 'branch-b',
  name: 'B',
  price: 1,
  image: '',
  categoryId: 'coffee',
);

class _OutOfOrderCatalog implements CatalogRepository {
  final branchA = Completer<List<ProductModel>>();
  final branchB = Completer<List<ProductModel>>();

  @override
  Future<List<CategoryModel>> getCategories({
    bool includeInactive = false,
  }) async => const [_category];

  @override
  Future<List<ProductModel>> getProducts({
    String? branchId,
    String? categoryId,
    int limit = CatalogLimits.products,
    int offset = 0,
  }) => branchId == 'branch-a' ? branchA.future : branchB.future;

  @override
  Future<List<BundleModel>> getBundles({
    String? branchId,
    int limit = CatalogLimits.bundles,
  }) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
