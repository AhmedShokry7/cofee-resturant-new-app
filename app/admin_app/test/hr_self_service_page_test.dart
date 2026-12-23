import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/hr/self_service/data/hr_self_service_repository.dart';
import 'package:admin_app/features/hr/self_service/manager/hr_self_service_cubit.dart';
import 'package:admin_app/features/hr/self_service/presentation/hr_self_service_page.dart';
import 'hr_compact_layout_support.dart';

class _SelfServiceRepository implements HrSelfServiceRepository {
  _SelfServiceRepository({
    this.history = const <Map<String, dynamic>>[],
    this.historyError = false,
    this.sessions = const <Map<String, dynamic>>[],
    this.attendanceBranches = const <Map<String, dynamic>>[
      {'id': 'branch-1', 'name_en': 'Downtown'},
    ],
  });

  final List<Map<String, dynamic>> history;
  final bool historyError;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> attendanceBranches;
  final List<Map<String, dynamic>> correctionRequests = [];

  @override
  Future<Map<String, dynamic>> loadReference() async => {
    'branches': [
      {'id': 'branch-1', 'name_en': 'Downtown'},
    ],
    'leave_types': [],
    'settings': {'business_time_zone': 'Asia/Riyadh'},
  };

  @override
  Future<Map<String, dynamic>> loadAttendance() async => {
    'open_session': {
      'branch_name_en': 'Downtown',
      'clock_in_local': '2026-12-20T08:00:00',
      'is_on_break': false,
    },
    'sessions': sessions,
  };

  @override
  Future<List<Map<String, dynamic>>> loadSchedules(String staffId) async => [];

  @override
  Future<List<Map<String, dynamic>>> loadLeaveRequests(String staffId) async =>
      [];

  @override
  Future<List<Map<String, dynamic>>> loadRequestHistory() async {
    if (historyError) throw StateError('Synthetic request history failure');
    return history;
  }

  @override
  Future<List<Map<String, dynamic>>> loadMyAttendanceBranches() async =>
      attendanceBranches;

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
  Future<void> requestAttendanceCorrection({
    required String staffId,
    required String? sessionId,
    required DateTime? clockInLocal,
    required DateTime? clockOutLocal,
    required String businessTimeZone,
    required String? branchId,
    required String reason,
  }) async {
    correctionRequests.add({
      'staff_id': staffId,
      'session_id': sessionId,
      'clock_in_local': clockInLocal,
      'clock_out_local': clockOutLocal,
      'branch_id': branchId,
      'time_zone': businessTimeZone,
      'reason': reason,
    });
  }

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

  testWidgets('attendance history offers a correction request for a session', (
    tester,
  ) async {
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: _SelfServiceRepository(
        sessions: [
          {
            'id': 'session-1',
            'branch_name_en': 'Downtown',
            'clock_in_local': '2026-12-20 08:00',
            'clock_out_local': '2026-12-20 16:00',
            'worked_minutes': 480,
          },
        ],
      ),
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

    expect(find.text('Request correction'), findsOneWidget);
    expect(find.text('Request missing attendance'), findsOneWidget);
    await tester.ensureVisible(find.text('Request correction'));
    await tester.tap(find.text('Request correction'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Currently recorded'), findsNWidgets(2));
    expect(find.text('Reason for correction'), findsOneWidget);
    expect(find.text('Submit for review'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('empty attendance offers a request for a missing record', (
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
    await tester.ensureVisible(find.text('Request missing attendance'));
    await tester.tap(find.text('Request missing attendance'));
    await tester.pumpAndSettle();

    expect(find.text('Set clock-out time'), findsNWidgets(2));
    expect(find.text('Attendance branch'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    expect(find.text('Reason for correction'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  test('self correction is submitted with only changed times', () async {
    final repository = _SelfServiceRepository();
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: repository,
    );
    await cubit.load();

    final submitted = await cubit.requestAttendanceCorrection(
      sessionId: 'session-1',
      clockInLocal: DateTime.utc(2026, 12, 20, 8, 15),
      clockOutLocal: null,
      branchId: null,
      reason: 'Terminal unavailable',
    );

    expect(submitted, isTrue);
    expect(repository.correctionRequests, [
      {
        'staff_id': 'staff-1',
        'session_id': 'session-1',
        'clock_in_local': DateTime.utc(2026, 12, 20, 8, 15),
        'clock_out_local': null,
        'branch_id': null,
        'time_zone': 'Asia/Riyadh',
        'reason': 'Terminal unavailable',
      },
    ]);
    await cubit.close();
  });

  test(
    'missing attendance requires a branch assigned to this employee',
    () async {
      final repository = _SelfServiceRepository();
      final cubit = HrSelfServiceCubit(
        staffId: 'staff-1',
        repository: repository,
      );
      await cubit.load();

      final denied = await cubit.requestAttendanceCorrection(
        sessionId: null,
        clockInLocal: DateTime.utc(2026, 12, 20, 8),
        clockOutLocal: null,
        branchId: 'branch-outside-scope',
        reason: 'Missed attendance',
      );
      final accepted = await cubit.requestAttendanceCorrection(
        sessionId: null,
        clockInLocal: DateTime.utc(2026, 12, 20, 8),
        clockOutLocal: null,
        branchId: 'branch-1',
        reason: 'Missed attendance',
      );

      expect(denied, isFalse);
      expect(accepted, isTrue);
      expect(repository.correctionRequests, [
        {
          'staff_id': 'staff-1',
          'session_id': null,
          'clock_in_local': DateTime.utc(2026, 12, 20, 8),
          'clock_out_local': null,
          'branch_id': 'branch-1',
          'time_zone': 'Asia/Riyadh',
          'reason': 'Missed attendance',
        },
      ]);
      await cubit.close();
    },
  );

  test(
    'missing attendance is unavailable when no branch is assigned',
    () async {
      final repository = _SelfServiceRepository(attendanceBranches: const []);
      final cubit = HrSelfServiceCubit(
        staffId: 'staff-1',
        repository: repository,
      );
      await cubit.load();

      final submitted = await cubit.requestAttendanceCorrection(
        sessionId: null,
        clockInLocal: DateTime.utc(2026, 12, 20, 8),
        clockOutLocal: null,
        branchId: null,
        reason: 'Missed attendance',
      );

      expect(submitted, isFalse);
      expect(repository.correctionRequests, isEmpty);
      await cubit.close();
    },
  );

  testWidgets('request history shows leave and attendance request details', (
    tester,
  ) async {
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: _SelfServiceRepository(
        history: [
          {
            'id': 'request-leave',
            'request_type': 'leave',
            'type_name_en': 'Annual leave',
            'status': 'pending',
            'starts_on': '2026-12-26',
            'ends_on': '2026-12-27',
            'days': 2,
            'created_at_local': '2026-12-20 09:10',
            'reviewed_at_local': '2026-12-20 10:00',
            'review_note': 'Reviewed by HR',
            'reason': 'Family time',
          },
          {
            'id': 'request-correction',
            'request_type': 'attendance_correction',
            'status': 'approved',
            'proposed_clock_in_local': '2026-12-19 08:00',
            'reason': 'Clock-in terminal was unavailable',
          },
        ],
      ),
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
    await tester.tap(find.text('Requests'));
    await tester.pumpAndSettle();

    expect(find.text('Request history'), findsOneWidget);
    expect(find.text('Annual leave'), findsOneWidget);
    expect(find.text('Attendance correction requests'), findsOneWidget);
    expect(find.text('Family time'), findsOneWidget);
    expect(find.text('Reviewed: 2026-12-20 10:00'), findsOneWidget);
    expect(find.text('Review note: Reviewed by HR'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('request history uses Arabic labels and status', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: _SelfServiceRepository(
        history: [
          {'id': 'request-leave', 'request_type': 'leave', 'status': 'pending'},
          {
            'id': 'request-correction',
            'request_type': 'attendance_correction',
            'status': 'approved',
          },
        ],
      ),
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
    await tester.tap(find.text('طلباتي'));
    await tester.pumpAndSettle();

    expect(find.text('سجل الطلبات'), findsOneWidget);
    expect(find.text('طلب إجازة'), findsOneWidget);
    expect(find.text('طلبات تصحيح الحضور'), findsOneWidget);
    expect(find.text('بانتظار المراجعة'), findsOneWidget);
    expect(find.text('موافق عليها'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('request history shows a clear empty state', (tester) async {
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
    await tester.tap(find.text('Requests'));
    await tester.pumpAndSettle();

    expect(find.text('No requests yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('request history has a retryable failure state', (tester) async {
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: _SelfServiceRepository(historyError: true),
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
    await tester.tap(find.text('Requests'));
    await tester.pumpAndSettle();

    expect(find.text('Could not load request history.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('self service fits compact RTL with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: _SelfServiceRepository(),
    );
    await cubit.load();
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSelfServicePage(staffId: 'staff-1', cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Downtown'), findsOneWidget);
    await cubit.close();
  });
}
