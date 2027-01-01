import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/hr/self_service/data/hr_self_service_repository.dart';
import 'package:admin_app/features/hr/self_service/manager/hr_self_service_cubit.dart';
import 'package:admin_app/features/hr/self_service/presentation/hr_self_service_page.dart';

import 'hr_compact_layout_support.dart';

class _SelfServiceRepository implements HrSelfServiceRepository {
  _SelfServiceRepository({
    this.history = const <Map<String, dynamic>>[],
    this.historyError = false,
    this.sessions = const <Map<String, dynamic>>[],
    this.onBreak = false,
    this.attendanceBranches = const <Map<String, dynamic>>[
      {'id': 'branch-1', 'name_en': 'Downtown'},
    ],
    this.overtimeAssignments = const <Map<String, dynamic>>[],
  });

  final List<Map<String, dynamic>> history;
  final bool historyError;
  final bool onBreak;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> attendanceBranches;
  final List<Map<String, dynamic>> overtimeAssignments;
  final List<Map<String, dynamic>> damageDeductions = [
    {
      'adjustment_id': 'adj-damage-1',
      'amount': 120,
      'effective_date': '2026-12-20',
      'reason': 'Cash discrepancy',
      'status': 'approved',
      'claimed': false,
      'worker_notified_at': '2026-12-20',
    },
  ];
  final List<Map<String, dynamic>> correctionRequests = [];
  final List<bool> workerFreedomResponses = [];
  Map<String, dynamic> overtimeConsent = {
    'calendar_year': DateTime.now().year,
    'used_hours': 720,
    'annual_default_hours': 720,
    'remaining_hours': 0,
    'consented': false,
  };

  @override
  Future<List<Map<String, dynamic>>> loadMyOvertimeAssignments() async =>
      overtimeAssignments;

  @override
  Future<void> acknowledgeOvertimeAssignment(String assignmentId) async {
    final row = overtimeAssignments.firstWhere(
      (item) => item['id'] == assignmentId,
    );
    row['received'] = true;
    row['received_at'] = '2027-01-01T10:00:00Z';
  }

  @override
  Future<Map<String, dynamic>> loadMyOvertimeConsent() async => overtimeConsent;

  @override
  Future<void> acceptOvertimeAbove720() async {
    overtimeConsent = {
      ...overtimeConsent,
      'consented': true,
      'consent_event_id': 'worker-consent-1',
      'overtime_worker_consent_event_id': 'worker-consent-1',
    };
  }

  @override
  Future<void> revokeOvertimeAbove720Consent() async {
    overtimeConsent = {
      ...overtimeConsent,
      'consented': false,
      'consent_event_id': null,
      'overtime_worker_consent_event_id': null,
      'revoked_at': '2027-01-01T10:00:00Z',
    };
  }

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
      'is_on_break': onBreak,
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
  Future<List<Map<String, dynamic>>> loadMyDamageDeductions() async =>
      damageDeductions;

  @override
  Future<void> acknowledgeArticle91Notice(String discrepancyId) async {
    final row = damageDeductions.firstWhere(
      (row) => row['article91_notice_id'] == discrepancyId,
    );
    row['notice_acknowledged_at'] = '2026-12-31T10:00:00Z';
  }

  @override
  Future<void> appealDamageDeduction(String adjustmentId, String reason) async {
    damageDeductions.firstWhere((row) => row['adjustment_id'] == adjustmentId)
      ..['appeal_id'] = 'appeal-1'
      ..['appeal_status'] = 'pending_review'
      ..['appeal_reason'] = reason;
  }

  @override
  Future<void> withdrawDamageAppeal(String appealId, String reason) async {
    final row = damageDeductions.firstWhere(
      (row) => row['appeal_id'] == appealId,
    );
    row['appeal_status'] = 'worker_withdrew';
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
  Future<void> endBreak({required bool workerFree}) async {
    workerFreedomResponses.add(workerFree);
  }
}

void main() {
  testWidgets('worker consent is explicitly confirmed and can be withdrawn', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    final repository = _SelfServiceRepository();
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: repository,
    );
    await cubit.load();
    await tester.pumpWidget(
      hrCompactRtlTestApp(HrSelfServicePage(staffId: 'staff-1', cubit: cubit)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(S.hrSelfOvertime));
    await tester.pumpAndSettle();

    expect(find.textContaining('ساعاتك المسجلة'), findsOneWidget);
    await tester.ensureVisible(find.text(S.hrSelfOvertimeConsentAccept));
    await tester.tap(find.text(S.hrSelfOvertimeConsentAccept));
    await tester.pumpAndSettle();
    expect(find.text(S.hrSelfOvertimeConsentConfirm), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, S.yes));
    await tester.pumpAndSettle();
    expect(cubit.state.overtimeConsent['consented'], isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(S.hrSelfOvertimeConsentRevoke), findsOneWidget);

    // Let the success toast dismiss before tapping the card action beneath it.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    final revokeButton = find.widgetWithText(
      OutlinedButton,
      S.hrSelfOvertimeConsentRevoke,
    );
    await tester.ensureVisible(revokeButton);
    await tester.tap(revokeButton);
    await tester.pumpAndSettle();
    expect(find.text(S.hrSelfOvertimeConsentRevokeConfirm), findsOneWidget);
    await tester.tap(
      find.widgetWithText(FilledButton, S.hrSelfOvertimeConsentRevoke),
    );
    await tester.pumpAndSettle();
    expect(cubit.state.overtimeConsent['consented'], isFalse);
    expect(find.text(S.hrSelfOvertimeConsentAccept), findsOneWidget);
    await cubit.close();
  });

  testWidgets('worker can confirm an overtime assignment receipt', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final repository = _SelfServiceRepository(
      overtimeAssignments: [
        {
          'id': 'assignment-1',
          'work_date': '2027-01-03',
          'planned_hours': 2.5,
          'reason': 'Cover evening rush',
          'received': false,
        },
      ],
    );
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: repository,
    );
    await cubit.load();
    await tester.pumpWidget(
      hrCompactRtlTestApp(HrSelfServicePage(staffId: 'staff-1', cubit: cubit)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.hrSelfOvertime));
    await tester.pumpAndSettle();

    expect(find.textContaining('2027-01-03'), findsOneWidget);
    expect(find.text(S.hrSelfOvertimeAssignmentReceiptHelp), findsOneWidget);
    await tester.ensureVisible(
      find.text(S.hrSelfOvertimeAssignmentAcknowledge),
    );
    await tester.tap(find.text(S.hrSelfOvertimeAssignmentAcknowledge));
    await tester.pumpAndSettle();
    expect(repository.overtimeAssignments.single['received'], isTrue);
    expect(
      find.text(S.hrSelfOvertimeAssignmentReceived),
      findsAtLeastNWidgets(1),
    );
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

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

  testWidgets('worker records their actual break freedom response', (
    tester,
  ) async {
    final repository = _SelfServiceRepository(onBreak: true);
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: repository,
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
    await tester.ensureVisible(find.text(S.hrSelfEndBreak));
    await tester.tap(find.text(S.hrSelfEndBreak));
    await tester.pumpAndSettle();

    expect(find.text(S.hrSelfBreakFreedomTitle), findsOneWidget);
    expect(find.text(S.hrSelfBreakFreedomPrompt), findsOneWidget);
    await tester.tap(find.text(S.hrSelfBreakFreedomNo));
    await tester.pumpAndSettle();

    expect(repository.workerFreedomResponses, [false]);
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

  testWidgets('worker can file and withdraw an internal damage appeal', (
    tester,
  ) async {
    final repository = _SelfServiceRepository();
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: repository,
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
    await tester.tap(find.text(S.hrSelfDamageDeductions));
    await tester.pumpAndSettle();
    expect(find.text(S.hrSelfDamageAppealHelp), findsOneWidget);
    await tester.tap(find.text(S.hrSelfDamageAppeal));
    await tester.pumpAndSettle();
    final reason = find.byType(TextField).last;
    await tester.enterText(reason, 'I dispute the amount and attribution.');
    await tester.tap(find.widgetWithText(FilledButton, S.save));
    await tester.pumpAndSettle();
    expect(find.text(S.hrSelfDamageAppealPending), findsWidgets);

    await tester.tap(find.text(S.hrSelfDamageAppealWithdrawn));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'I withdraw my concern.',
    );
    await tester.tap(find.widgetWithText(FilledButton, S.save));
    await tester.pumpAndSettle();
    expect(find.text(S.hrSelfDamageAppealWithdrawn), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('employee can see court award, refund balance, and deadline', (
    tester,
  ) async {
    final repository = _SelfServiceRepository();
    repository.damageDeductions.first.addAll({
      'appeal_status': 'court_decided',
      'court_judgment_date': '2026-12-29',
      'court_award_amount': 50,
      'court_refund_due': 25,
      'court_refund_paid': 10,
      'court_refund_deadline': '2027-01-05',
      'court_refund_overdue': false,
    });
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: repository,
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
    await tester.tap(find.text(S.hrSelfDamageDeductions));
    await tester.pumpAndSettle();
    expect(find.textContaining('2026-12-29'), findsOneWidget);
    expect(find.textContaining('25'), findsOneWidget);
    expect(find.textContaining('10'), findsOneWidget);
    expect(find.textContaining('2027-01-05'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('worker confirms notice receipt without agreeing to the charge', (
    tester,
  ) async {
    final repository = _SelfServiceRepository();
    repository.damageDeductions.first.addAll({
      'article91_notice_id': 'discrepancy-1',
      'notice_branch_name_en': 'Downtown',
      'notice_liability_evidence': 'Register close report attached',
      'notice_acknowledged_at': null,
    });
    final cubit = HrSelfServiceCubit(
      staffId: 'staff-1',
      repository: repository,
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
    await tester.tap(find.text(S.hrSelfDamageDeductions));
    await tester.pumpAndSettle();
    expect(find.text(S.hrSelfDamageReceiptOnly), findsOneWidget);
    expect(find.textContaining('Downtown'), findsOneWidget);
    expect(
      find.textContaining('Register close report attached'),
      findsOneWidget,
    );
    await tester.tap(find.text(S.hrSelfDamageNoticeReceipt));
    await tester.pumpAndSettle();
    expect(find.textContaining(S.hrSelfDamageNoticeReceived), findsOneWidget);
    expect(find.text(S.hrSelfDamageReceiptOnly), findsOneWidget);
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
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Downtown'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('self service meets contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      AppLocale.instance.debugSet(AppLanguage.arabic);
      final cubit = HrSelfServiceCubit(
        staffId: 'staff-1',
        repository: _SelfServiceRepository(),
      );
      addTearDown(cubit.close);
      await cubit.load();
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrSelfServicePage(staffId: 'staff-1', cubit: cubit),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      semantics.dispose();
      AppLocale.instance.debugSet(AppLanguage.english);
    }
  });
}
