import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/catalog/admin_catalog_snapshot.dart';
import 'package:admin_app/core/models/admin_category.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/features/catalog/data/repositories/admin_product_repository.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_category_cubit.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_category_state.dart';

class _DeferredCategoryRepository extends AdminProductRepository {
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

class _DeferredCategoryMutationRepository extends _DeferredCategoryRepository {
  final created = Completer<AdminCategory>();
  final updated = Completer<AdminCategory>();
  final deleteRequests = <Completer<void>>[];
  final setActive = Completer<void>();
  final updateImage = Completer<void>();
  final uploadImage = Completer<String>();

  @override
  Future<AdminCategory> createCategory({
    required String nameAr,
    required String nameEn,
    String? descriptionAr,
    String? descriptionEn,
  }) => created.future;

  @override
  Future<AdminCategory> updateCategory({
    required String categoryId,
    required String nameAr,
    required String nameEn,
    String? descriptionAr,
    String? descriptionEn,
  }) => updated.future;

  @override
  Future<void> deleteCategory(String categoryId) {
    final request = Completer<void>();
    deleteRequests.add(request);
    return request.future;
  }

  @override
  Future<void> setCategoryActive(String categoryId, bool isActive) =>
      setActive.future;

  @override
  Future<void> updateCategoryImage(String categoryId, String? imageUrl) =>
      updateImage.future;

  @override
  Future<String> uploadCategoryImage({
    required String categoryId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    void Function(AdminImageUploadPhase phase)? onPhase,
  }) => uploadImage.future;
}

AdminCatalogSnapshot _snapshot(String id) => AdminCatalogSnapshot(
  products: const <Never>[],
  categories: [AdminCategory(id: id, nameAr: id, nameEn: id)],
);

void main() {
  test(
    'a retained category page reloads when it becomes visible again',
    () async {
      final repository = _DeferredCategoryRepository();
      final cubit = AdminCategoryCubit(repository: repository);

      final initial = cubit.load();
      repository.requests.single.complete(_snapshot('initial'));
      await initial;
      cubit.setShown(false);
      cubit.setShown(true);
      await Future<void>.delayed(Duration.zero);

      expect(repository.requests, hasLength(2));
      repository.requests.last.complete(_snapshot('reloaded'));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.categories.single.id, 'reloaded');
      await cubit.close();
    },
  );

  test('only the latest category catalog load is published', () async {
    final repository = _DeferredCategoryRepository();
    final cubit = AdminCategoryCubit(repository: repository);

    final older = cubit.load();
    final newer = cubit.load();
    repository.requests[1].complete(_snapshot('newer'));
    await newer;
    repository.requests[0].complete(_snapshot('older'));
    await older;

    expect(cubit.state.status, AdminCategoryStatus.ready);
    expect(cubit.state.categories.single.id, 'newer');
    await cubit.close();
  });

  test('a category catalog result completing after close is ignored', () async {
    final repository = _DeferredCategoryRepository();
    final cubit = AdminCategoryCubit(repository: repository);
    final load = cubit.load();
    await cubit.close();

    repository.requests.single.complete(_snapshot('late'));
    await load;

    expect(cubit.isClosed, isTrue);
  });

  test('category writes completing after close do not emit', () async {
    final repository = _DeferredCategoryMutationRepository();
    final cubit = AdminCategoryCubit(repository: repository);
    cubit.selectMany(const ['bulk-category']);
    final operations = <Future<Object?>>[
      cubit.createCategory(nameAr: 'جديد', nameEn: 'New'),
      cubit.updateCategory(
        categoryId: 'category',
        nameAr: 'محدّث',
        nameEn: 'Updated',
      ),
      cubit.deleteCategory('direct-delete'),
      cubit.toggleActive(
        const AdminCategory(id: 'category', nameAr: 'فئة', nameEn: 'Category'),
      ),
      cubit.updateCategoryImage('category', 'https://example.test/image.png'),
      cubit.uploadCategoryImage(
        categoryId: 'category',
        bytes: Uint8List(0),
        fileName: 'fixture.png',
        contentType: 'image/png',
      ),
      cubit.deleteSelected(),
    ];
    expect(repository.deleteRequests, hasLength(2));

    await cubit.close();
    repository
      ..created.complete(
        const AdminCategory(id: 'created', nameAr: 'جديد', nameEn: 'New'),
      )
      ..updated.complete(
        const AdminCategory(id: 'category', nameAr: 'محدّث', nameEn: 'Updated'),
      )
      ..deleteRequests[0].complete()
      ..deleteRequests[1].complete()
      ..setActive.complete()
      ..updateImage.complete()
      ..uploadImage.complete('https://example.test/uploaded.png');

    await expectLater(Future.wait(operations), completes);
    expect(cubit.state.categories, isEmpty);
  });
}
