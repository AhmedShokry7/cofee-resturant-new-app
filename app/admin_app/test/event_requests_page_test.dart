import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/features/tables/domain/entities/dining_overview.dart';
import 'package:admin_app/features/tables/domain/entities/dining_floor_element_position.dart';
import 'package:admin_app/features/tables/domain/entities/dining_reservation_draft.dart';
import 'package:admin_app/features/tables/domain/entities/dining_table_draft.dart';
import 'package:admin_app/features/tables/domain/repositories/dining_table_repository.dart';
import 'package:admin_app/features/tables/presentation/manager/dining_tables_cubit.dart';
import 'package:admin_app/features/tables/presentation/pages/event_requests_page.dart';

class _EventRequestsRepository implements DiningTableRepository {
  @override
  Future<DiningOverview> loadOverview({String? branchId}) async =>
      const DiningOverview(branchId: 'branch-1');

  @override
  Future<List<Map<String, dynamic>>> loadEventRequests({
    String? branchId,
  }) async => const [];

  @override
  Future<DiningTableSaveOutcome> saveTable(DiningTableDraft draft) async =>
      DiningTableSaveOutcome.saved;

  @override
  Future<DiningTableMutationOutcome> setTableLayoutPosition(
    String tableId,
    double x,
    double y,
  ) async => DiningTableMutationOutcome.success;

  @override
  Future<DiningTableMutationOutcome> saveDiningFloorLayout(
    String branchId,
    Map<String, DiningFloorElementPosition> tablePositions,
    Map<String, DiningFloorElementPosition> elementPositions,
  ) async => DiningTableMutationOutcome.success;

  @override
  Future<DiningTableMutationOutcome> setTableActive(
    String tableId,
    bool active,
  ) async => DiningTableMutationOutcome.success;

  @override
  Future<DiningTableMutationOutcome> deleteTable(String tableId) async =>
      DiningTableMutationOutcome.success;

  @override
  Future<DiningReservationSaveOutcome> saveReservation(
    DiningReservationDraft draft,
  ) async => DiningReservationSaveOutcome.saved;

  @override
  Future<DiningReservationStatusOutcome> setReservationStatus(
    String reservationId,
    String status,
  ) async => DiningReservationStatusOutcome.success;

  @override
  Future<CustomerReservationReviewOutcome> reviewCustomerReservation({
    required String reservationId,
    required bool accept,
    String? tableId,
  }) async => CustomerReservationReviewOutcome.success;
}

void main() {
  testWidgets('event request section tabs render at the increased height', (
    tester,
  ) async {
    final cubit = DiningTablesCubit(repository: _EventRequestsRepository());
    await cubit.refresh();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: EventRequestsPage(cubit: cubit, canManage: true)),
      ),
    );
    await tester.pump();

    final tabs = find.byKey(const Key('event-request-sections'));
    expect(tabs, findsOneWidget);
    expect(tester.getSize(tabs).height, 52);

    final activeTab = find.byKey(const Key('event-request-review'));
    expect(activeTab, findsOneWidget);
    expect(tester.getSize(activeTab).height, 48);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('event-request-archive')));
    await tester.pumpAndSettle();
    final archiveTab = tester.widget<AnimatedContainer>(
      find.byKey(const Key('event-request-archive')),
    );
    expect(
      (archiveTab.decoration! as BoxDecoration).color,
      AppColor.primaryColor,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });
}
