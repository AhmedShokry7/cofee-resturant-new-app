import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/hr/self_service/data/hr_self_service_repository.dart';
import 'package:admin_app/features/hr/self_service/manager/hr_self_service_cubit.dart';
import 'package:admin_app/features/hr/self_service/presentation/hr_self_service_page.dart';

class _SelfServiceRepository implements HrSelfServiceRepository {
  @override
  Future<List<Map<String, dynamic>>> loadBranches() async => [
    {'id': 'branch-1', 'name_en': 'Downtown'},
  ];

  @override
  Future<Map<String, dynamic>> loadAttendance() async => {
    'open_session': {
      'branch_name_en': 'Downtown',
      'clock_in_local': '2026-12-20T08:00:00',
      'is_on_break': false,
    },
    'sessions': const [],
  };

  @override
  Future<List<Map<String, dynamic>>> loadSchedules(String staffId) async => [];

  @override
  Future<List<Map<String, dynamic>>> loadLeaveTypes() async => [];

  @override
  Future<List<Map<String, dynamic>>> loadLeaveRequests(String staffId) async =>
      [];

  @override
  Future<void> requestLeave({
    required String leaveTypeId,
    required DateTime startsOn,
    required DateTime endsOn,
    required String reason,
  }) async {}

  @override
  Future<void> cancelLeaveRequest(String requestId) async {}

  @override
  Future<void> clockIn(String branchId) async {}

  @override
  Future<void> clockOut() async {}

  @override
  Future<void> startBreak() async {}

  @override
  Future<void> endBreak() async {}
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('open attendance shows the branch returned by attendance RPC', (
    tester,
  ) async {
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: _SelfServiceRepository(),
    );
    await cubit.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrSelfServicePage(staffId: 'staff-1', cubit: cubit),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Downtown'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });
}
