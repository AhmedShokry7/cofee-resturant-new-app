import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/catalog/admin_catalog_snapshot.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';
import 'package:admin_app/features/banners/domain/repositories/banner_repository.dart';
import 'package:admin_app/features/banners/presentation/manager/admin_banner_cubit.dart';
import 'package:admin_app/features/bundles/domain/entities/admin_bundle.dart';
import 'package:admin_app/features/bundles/domain/repositories/bundle_repository.dart';
import 'package:admin_app/features/bundles/presentation/manager/admin_bundle_cubit.dart';
import 'package:admin_app/features/catalog/data/repositories/admin_product_repository.dart';
import 'package:admin_app/features/option_groups/domain/entities/admin_option_group.dart';
import 'package:admin_app/features/option_groups/domain/repositories/option_group_repository.dart';
import 'package:admin_app/features/option_groups/presentation/manager/admin_option_group_cubit.dart';

class _BannerRepository implements BannerRepository {
  final create = Completer<AdminBanner>();

  @override
  Future<AdminBanner> createBanner(AdminBanner banner) => create.future;
  @override
  Future<void> deleteBanner(String id) async {}
  @override
  Future<void> deleteBannerImageFile(String? imageUrl) async {}
  @override
  Future<List<AdminBanner>> loadBanners() async => const [];
  @override
  Future<void> saveBannerLinks({
    required String bannerId,
    required List<String> productIds,
    required List<String> categoryIds,
  }) async {}
  @override
  Future<void> setPublished(String id, bool value) async {}
  @override
  Future<void> updateBanner(AdminBanner banner) async {}
  @override
  Future<void> updateBannerImage(String bannerId, String? imageUrl) async {}
  @override
  Future<String> uploadBannerImage({
    String? bannerId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) async => 'https://example.test/banner.png';
}

class _BundleRepository implements BundleRepository {
  final create = Completer<AdminBundle>();
  final bundles = <AdminBundle>[];
  final deletes = <Completer<void>>[];

  @override
  Future<AdminBundle> createBundle(AdminBundle bundle) => create.future;
  @override
  Future<void> deleteBundle(String bundleId) {
    final request = Completer<void>();
    deletes.add(request);
    return request.future;
  }

  @override
  Future<void> deleteBundleImageFile(String? imageUrl) async {}
  @override
  Future<List<AdminBundle>> loadBundles() async => bundles;
  @override
  Future<List<Map<String, dynamic>>> loadProducts() async => const [];
  @override
  Future<void> setBundleActive(String bundleId, bool isActive) async {}
  @override
  Future<AdminBundle> updateBundle(AdminBundle bundle) async => bundle;
  @override
  Future<void> updateBundleImage(String bundleId, String? imageUrl) async {}
  @override
  Future<String> uploadBundleImage({
    String? bundleId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    void Function(AdminImageUploadPhase phase)? onPhase,
  }) async => 'https://example.test/bundle.png';
}

class _OptionGroupRepository implements OptionGroupRepository {
  final create = Completer<AdminOptionGroup>();

  @override
  Future<AdminOptionGroup> createGroup(AdminOptionGroup group) => create.future;
  @override
  Future<void> deleteGroup(String groupId) async {}
  @override
  Future<List<AdminOptionGroup>> loadGroups() async => const [];
  @override
  Future<void> setGroupActive(String groupId, bool isActive) async {}
  @override
  Future<AdminOptionGroup> updateGroup(AdminOptionGroup group) async => group;
}

class _CatalogRepository extends AdminProductRepository {
  @override
  Future<AdminCatalogSnapshot> loadCatalog({
    String? branchId,
    int? limit,
    int offset = 0,
    String? search,
  }) async =>
      const AdminCatalogSnapshot(products: [], categories: [], total: 0);
}

void main() {
  test('banner create completing after close does not emit', () async {
    final repository = _BannerRepository();
    final cubit = AdminBannerCubit(repository: repository);
    const banner = AdminBanner(
      id: 'b1',
      titleAr: 'عنوان',
      titleEn: 'Title',
      imageUrl: '',
      targetType: 'none',
    );
    final write = cubit.createBanner(banner);
    await cubit.close();
    final closedState = cubit.state;
    repository.create.complete(banner);
    await write;
    expect(identical(cubit.state, closedState), isTrue);
  });

  test('bundle create completing after close does not emit', () async {
    final repository = _BundleRepository();
    final cubit = AdminBundleCubit(
      repository: repository,
      productRepository: _CatalogRepository(),
    );
    const bundle = AdminBundle(id: 'b1', nameAr: 'باقة', nameEn: 'Bundle');
    final write = cubit.createBundle(bundle);
    await cubit.close();
    final closedState = cubit.state;
    repository.create.complete(bundle);
    await write;
    expect(identical(cubit.state, closedState), isTrue);
  });

  test('bundle bulk deletion stops after close during a delete', () async {
    final first = const AdminBundle(
      id: 'b1',
      nameAr: 'الأولى',
      nameEn: 'First',
    );
    final second = const AdminBundle(
      id: 'b2',
      nameAr: 'الثانية',
      nameEn: 'Second',
    );
    final repository = _BundleRepository()..bundles.addAll([first, second]);
    final cubit = AdminBundleCubit(
      repository: repository,
      productRepository: _CatalogRepository(),
    );
    await cubit.load();
    cubit.selectMany(['b1', 'b2']);
    final deletion = cubit.deleteSelected();
    expect(repository.deletes, hasLength(1));

    await cubit.close();
    repository.deletes.single.complete();
    expect(await deletion, (deleted: 1, failed: 0));
    expect(repository.deletes, hasLength(1));
  });

  test('option-group create completing after close does not emit', () async {
    final repository = _OptionGroupRepository();
    final cubit = AdminOptionGroupCubit(
      repository: repository,
      catalog: _CatalogRepository(),
    );
    const group = AdminOptionGroup(
      code: 'size',
      nameAr: 'الحجم',
      nameEn: 'Size',
    );
    final write = cubit.createGroup(group);
    await cubit.close();
    final closedState = cubit.state;
    repository.create.complete(group);
    await write;
    expect(identical(cubit.state, closedState), isTrue);
  });
}
