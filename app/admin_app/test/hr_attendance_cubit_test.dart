import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart'
    show Scrollable, Size, TextScaler, ValueKey;
import 'package:material_ui/material_ui.dart' as mui;
import 'package:admin_app/features/hr/attendance/data/hr_attendance_repository.dart';
import 'package:admin_app/features/hr/attendance/manager/hr_attendance_cubit.dart';
import 'package:admin_app/features/hr/attendance/presentation/hr_attendance_page.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/locale/app_strings.dart';

import 'hr_compact_layout_support.dart';

class _FakeAttendanceRepository implements HrAttendanceRepository {
  String? lastBranch;
  String? reviewedId;
  bool? approved;

  @override
  Future<List<Map<String, dynamic>>> loadBranches() async => [
    {'id': 'branch-1', 'name_en': 'North'},
  ];

  @override
  Future<List<Map<String, dynamic>>> loadAttendanceStaff() async => [
    {'staff_id': 'staff-1', 'full_name': 'Sam'},
  ];

  @override
  Future<List<Map<String, dynamic>>> loadAttendance({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async {
    lastBranch = branchId;
    return [
      {
        'id': 'session-1',
        'staff_name': 'Sam',
        'date_local': '2026-12-31',
        'clock_in_local': '2026-12-31 08:00',
        'clock_out_local': '2026-12-31 18:00',
        'worked_minutes': 540,
        'actual_break_segments': [
          {
            'segment_no': 1,
            'started_at_local': '2026-12-31 13:00',
            'ended_at_local': '2026-12-31 13:30',
            'worker_free_attested': true,
          },
          {
            'segment_no': 2,
            'started_at_local': '2026-12-31 16:00',
            'ended_at_local': '2026-12-31 16:30',
            'worker_free_attested': false,
          },
        ],
      },
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> loadCorrections() async => [
    {'id': 'correction-1', 'status': 'pending'},
  ];

  @override
  Future<void> reviewCorrection({
    required String correctionId,
    required bool approve,
    required String note,
  }) async {
    reviewedId = correctionId;
    approved = approve;
  }

  @override
  Future<void> requestAttendanceRecord({
    required String staffId,
    required String branchId,
    required DateTime date,
    required String clockIn,
    String? clockOut,
    required String reason,
  }) async {}
}

void main() {
  test(
    'loads attendance and correction inbox within the selected scope',
    () async {
      final repository = _FakeAttendanceRepository();
      final cubit = HrAttendanceCubit(repository: repository, canReview: true);
      await cubit.load(branchId: 'branch-1');

      expect(cubit.state.status, HrAttendanceStatus.ready);
      expect(repository.lastBranch, 'branch-1');
      expect(cubit.state.sessions, hasLength(1));
      expect(cubit.state.corrections, hasLength(1));
      expect(cubit.state.branches.single['id'], 'branch-1');
      await cubit.close();
    },
  );

  test('refuses invalid or overlong server date ranges', () async {
    final repository = _FakeAttendanceRepository();
    final cubit = HrAttendanceCubit(repository: repository);
    final start = DateTime(2026, 1, 1);
    await cubit.load(from: start, to: start.add(const Duration(days: 93)));

    expect(cubit.state.error, 'hr_date_range_invalid');
    expect(repository.lastBranch, isNull);
    await cubit.close();
  });

  test('reviews a correction through the review contract', () async {
    final repository = _FakeAttendanceRepository();
    final cubit = HrAttendanceCubit(repository: repository, canReview: true);
    await cubit.review(
      correctionId: 'correction-1',
      approve: false,
      note: 'Missing evidence',
    );

    expect(repository.reviewedId, 'correction-1');
    expect(repository.approved, isFalse);
    expect(cubit.state.reviewing, isFalse);
    await cubit.close();
  });

  testWidgets('attendance page fits compact RTL with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final searchController = AdminSearchController();
    addTearDown(searchController.dispose);
    final cubit = HrAttendanceCubit(
      repository: _FakeAttendanceRepository(),
      canReview: true,
    );
    await cubit.load(branchId: 'branch-1');
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrAttendancePage(
          searchController: searchController,
          canReview: true,
          cubit: cubit,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Sam'),
      240,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(S.hrActualBreakSegmentsTitle), findsOneWidget);
    expect(find.text(S.hrActualBreakFreedomNo), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('attendance page reflows at 200% text in compact RTL', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final searchController = AdminSearchController();
    addTearDown(searchController.dispose);
    final cubit = HrAttendanceCubit(
      repository: _FakeAttendanceRepository(),
      canReview: true,
    );
    addTearDown(cubit.close);
    await cubit.load(branchId: 'branch-1');
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrAttendancePage(
          searchController: searchController,
          canReview: true,
          cubit: cubit,
        ),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.hrAttendance), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('attendance page meets contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      final searchController = AdminSearchController();
      addTearDown(searchController.dispose);
      final cubit = HrAttendanceCubit(
        repository: _FakeAttendanceRepository(),
        canReview: true,
      );
      addTearDown(cubit.close);
      await cubit.load(branchId: 'branch-1');
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrAttendancePage(
            searchController: searchController,
            canReview: true,
            cubit: cubit,
          ),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('desktop attendance table exposes break details by tooltip', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final searchController = AdminSearchController();
    addTearDown(searchController.dispose);
    final cubit = HrAttendanceCubit(
      repository: _FakeAttendanceRepository(),
      canReview: true,
    );
    await cubit.load(branchId: 'branch-1');
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrAttendancePage(
          searchController: searchController,
          canReview: true,
          cubit: cubit,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tooltip = tester.widget<mui.Tooltip>(
      find.byKey(const ValueKey('hr-break-summary-session-1')),
    );
    expect(tooltip.message, contains('13:00 — 13:30'));
    expect(tooltip.message, contains(S.hrActualBreakFreedomNo));
    expect(tester.takeException(), isNull);
    await cubit.close();
  });
}
