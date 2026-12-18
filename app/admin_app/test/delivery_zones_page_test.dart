import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/models/admin_branch.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/branches/domain/entities/admin_branch_draft.dart';
import 'package:admin_app/features/branches/domain/entities/admin_branch_metrics.dart';
import 'package:admin_app/features/branches/domain/entities/branch_mutation_outcome.dart';
import 'package:admin_app/features/branches/domain/entities/branch_save_outcome.dart';
import 'package:admin_app/features/branches/domain/repositories/branch_repository.dart';
import 'package:admin_app/features/branches/presentation/manager/admin_branch_cubit.dart';
import 'package:admin_app/features/branches/presentation/pages/delivery_zones_page.dart';

class _FakeBranchRepository implements BranchRepository {
  @override
  Future<List<AdminBranch>> loadBranches() async => const [
    AdminBranch(
      id: 'north',
      code: 'NORTH',
      nameAr: 'الفرع الشمالي',
      nameEn: 'North branch',
      address: 'Northern district',
      latitude: 24.8,
      longitude: 46.7,
      zoneCount: 3,
    ),
    AdminBranch(
      id: 'south',
      code: 'SOUTH',
      nameAr: 'الفرع الجنوبي',
      nameEn: 'South branch',
      address: 'Southern district',
      latitude: 24.6,
      longitude: 46.6,
      zoneCount: 1,
      isActive: false,
    ),
  ];

  @override
  Future<AdminBranchMetrics> loadMetrics() async =>
      const AdminBranchMetrics(total: 2, active: 1, inactive: 1);

  @override
  Future<BranchSaveOutcome> saveBranch(AdminBranchDraft draft) async =>
      BranchSaveOutcome.saved;

  @override
  Future<BranchMutationOutcome> setBranchActive(
    String branchId,
    bool active,
  ) async => BranchMutationOutcome.success;

  @override
  Future<BranchMutationOutcome> deleteBranch(String branchId) async =>
      BranchMutationOutcome.success;

  @override
  Future<BranchMutationOutcome> setBranchImage(
    String branchId,
    String? imageUrl,
  ) async => BranchMutationOutcome.success;

  @override
  Future<BranchMutationOutcome> uploadBranchImage({
    required String branchId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    void Function(AdminImageUploadPhase phase)? onPhase,
  }) async => BranchMutationOutcome.success;

  @override
  Future<void> deleteBranchImageFile(String? imageUrl) async {}
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('delivery zones are presented as responsive branch cards', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cubit = AdminBranchCubit(repository: _FakeBranchRepository());
    await cubit.load();
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(
          body: DeliveryZonesPage(
            searchController: AdminSearchController(),
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('delivery-zone-branch-grid')), findsOneWidget);
    expect(find.byKey(const Key('delivery-zone-branch-north')), findsOneWidget);
    expect(find.byKey(const Key('delivery-zone-branch-south')), findsOneWidget);
    expect(find.text('North branch'), findsOneWidget);
    expect(find.text('3 zones'), findsOneWidget);
  });
}
