import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/hr/schedules/domain/hr_schedule.dart';
import 'package:admin_app/features/hr/schedules/domain/hr_schedule_repository.dart';
import 'package:admin_app/features/hr/schedules/presentation/hr_schedules_cubit.dart';
import 'package:admin_app/features/hr/schedules/presentation/hr_schedules_page.dart';
import 'package:admin_app/core/locale/app_strings.dart';

import 'hr_compact_layout_support.dart';

class _FakeScheduleRepository implements HrScheduleRepository {
  _FakeScheduleRepository({this.schedules = const []});

  final List<HrSchedule> schedules;

  @override
  Future<(List<HrScheduleBranch>, List<HrScheduleEmployee>)> loadReference({
    required bool canReadEmployees,
  }) async => (
    [const HrScheduleBranch('branch-1', 'الفرع', 'Branch')],
    canReadEmployees
        ? <HrScheduleEmployee>[const HrScheduleEmployee('staff-1', 'Employee')]
        : <HrScheduleEmployee>[],
  );

  @override
  Future<List<HrSchedule>> loadSchedules({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => schedules;

  @override
  Future<void> saveSchedule({
    required String staffId,
    required String branchId,
    required DateTime start,
    required DateTime end,
    required int breakMinutes,
    required String status,
    required String note,
    String? id,
  }) async {}

  @override
  Future<void> setStatus(String id, String status) async {}
}

void main() {
  testWidgets('schedule assignment requires employee read permission', (
    tester,
  ) async {
    final cubit = HrSchedulesCubit(repository: _FakeScheduleRepository());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrSchedulesPage(
            canManage: true,
            canReadEmployees: false,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.hrScheduleEmployeePickerRequired), findsOneWidget);
    expect(find.text(S.hrCreateSchedule), findsNothing);
    await cubit.close();
  });

  testWidgets(
    'schedule manager can start a draft when employee data is in scope',
    (tester) async {
      final cubit = HrSchedulesCubit(repository: _FakeScheduleRepository());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HrSchedulesPage(
              canManage: true,
              canReadEmployees: true,
              cubit: cubit,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(S.hrCreateOneOffShift), findsOneWidget);
      expect(find.text(S.hrAssignSchedulePattern), findsOneWidget);
      await cubit.close();
    },
  );

  testWidgets('schedule rows are grouped under one employee card', (
    tester,
  ) async {
    final now = DateUtils.dateOnly(DateTime.now());
    final cubit = HrSchedulesCubit(
      repository: _FakeScheduleRepository(
        schedules: [
          HrSchedule(
            id: 'shift-1',
            staffId: 'staff-1',
            staffName: 'Employee',
            branchId: 'branch-1',
            branchName: 'Branch',
            start: now.add(const Duration(hours: 8)),
            end: now.add(const Duration(hours: 16)),
            breakMinutes: 30,
            status: 'published',
            approvedLeaveConflict: true,
          ),
          HrSchedule(
            id: 'shift-2',
            staffId: 'staff-1',
            staffName: 'Employee',
            branchId: 'branch-1',
            branchName: 'Branch',
            start: now.add(const Duration(days: 1, hours: 8)),
            end: now.add(const Duration(days: 1, hours: 16)),
            breakMinutes: 30,
            status: 'draft',
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrSchedulesPage(
            canManage: true,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Employee'), findsOneWidget);
    expect(find.text(S.hrScheduleEmployeeShiftCount(2)), findsOneWidget);
    await tester.tap(find.text('Employee'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        '${S.hrShiftStart}: 08:00  ·  ${S.hrShiftEnd}: 16:00  ·  ${S.hrBreakMinutes}: 30',
      ),
      findsNWidgets(2),
    );
    expect(find.text(S.hrScheduleLeaveConflict), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('schedule page fits compact RTL with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final cubit = HrSchedulesCubit(repository: _FakeScheduleRepository());
    final from = DateTime(2026, 12, 22);
    await cubit.load(
      from: from,
      to: from.add(const Duration(days: 13)),
      canReadEmployees: true,
    );
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSchedulesPage(canManage: true, canReadEmployees: true, cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(S.hrCreateOneOffShift), findsOneWidget);
    await cubit.close();
  });
}
