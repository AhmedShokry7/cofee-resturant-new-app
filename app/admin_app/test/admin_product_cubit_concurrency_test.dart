import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/catalog/admin_catalog_snapshot.dart';
import 'package:admin_app/core/models/admin_category.dart';
import 'package:admin_app/core/models/admin_product.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/features/catalog/data/repositories/admin_product_repository.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_product_cubit.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_product_state.dart';

class _DeferredCatalogRepository extends AdminProductRepository {
  final requests = <Completer<AdminCatalogSnapshot>>[];

  @override
  Future<AdminCatalogSnapshot> loadCatalog({
    String? branchId,
    int? limit,
    int offset = 0,
    String? search,
  }) {
    final request = Completer<AdminCatalogSnapshot>();
    requests.add(request);
    return request.future;
  }
}

class _DeferredProductMutationRepository extends _DeferredCatalogRepository {
  final save = Completer<AdminProduct>();
  final category = Completer<AdminCategory>();
  final featured = Completer<void>();
  final image = Completer<List<AdminProductImage>>();
  final deletes = <Completer<void>>[];

  @override
  Future<AdminProduct> saveProduct(AdminProduct product, {String? branchId}) =>
      save.future;

  @override
  Future<AdminCategory> createCategory({
    required String nameAr,
    required String nameEn,
    String? descriptionAr,
    String? descriptionEn,
  }) => category.future;

  @override
  Future<void> setFeatured(String productId, bool isFeatured) =>
      featured.future;

  @override
  Future<void> deleteProduct(String productId) {
    final request = Completer<void>();
    deletes.add(request);
    return request.future;
  }

  @override
  Future<List<AdminProductImage>> addProductImage({
    required String productId,
    required String imageUrl,
  }) => image.future;
}

AdminProduct _product(String id) => AdminProduct(
  id: id,
  nameAr: 'منتج $id',
  nameEn: 'Product $id',
  sku: 'SKU-$id',
  slug: 'product-$id',
  basePrice: 10,
  stockQuantity: 1,
);

AdminCatalogSnapshot _snapshot(String id) => AdminCatalogSnapshot(
  products: [_product(id)],
  categories: const [],
  branchId: 'branch-$id',
  total: 1,
);

void main() {
  test(
    'only the latest catalog request publishes its branch and rows',
    () async {
      final repository = _DeferredCatalogRepository();
      final cubit = AdminProductCubit(repository: repository);

      final older = cubit.load(search: 'older');
      final newer = cubit.load(search: 'newer');
      repository.requests[1].complete(_snapshot('newer'));
      await newer;
      repository.requests[0].complete(_snapshot('older'));
      await older;

      expect(cubit.state.status, AdminProductStatus.ready);
      expect(cubit.state.search, 'newer');
      expect(cubit.state.branchId, 'branch-newer');
      expect(cubit.state.products.single.id, 'newer');
      await cubit.close();
    },
  );

  test('a catalog response completing after close is ignored', () async {
    final repository = _DeferredCatalogRepository();
    final cubit = AdminProductCubit(repository: repository);
    final load = cubit.load();
    await cubit.close();

    repository.requests.single.complete(_snapshot('late'));
    await load;

    expect(cubit.isClosed, isTrue);
  });

  test('product mutations completing after close do not emit', () async {
    final repository = _DeferredProductMutationRepository();
    final cubit = AdminProductCubit(repository: repository);
    final load = cubit.load();
    repository.requests.single.complete(_snapshot('p1'));
    await load;
    cubit.toggleSelection('p1');
    final product = cubit.state.products.single;
    final operations = <Future<Object?>>[
      cubit.saveProduct(product).then<Object?>((_) => null),
      cubit.deleteProduct('p1').then<Object?>((_) => null),
      cubit.createCategory(nameAr: 'فئة', nameEn: 'Category'),
      cubit.toggleFeatured(product).then<Object?>((_) => null),
      cubit.addProductImage(
        productId: 'p1',
        imageUrl: 'https://example.test/p.png',
      ),
      cubit.deleteSelectedProducts().then<Object?>((_) => null),
    ];
    await cubit.close();
    final closedState = cubit.state;

    repository.save.complete(product);
    repository.category.complete(
      const AdminCategory(id: 'c1', nameAr: 'فئة', nameEn: 'Category'),
    );
    repository.featured.complete();
    repository.image.complete(const <AdminProductImage>[]);
    for (final request in repository.deletes) {
      request.complete();
    }
    await Future.wait(operations);

    expect(identical(cubit.state, closedState), isTrue);
  });
}
