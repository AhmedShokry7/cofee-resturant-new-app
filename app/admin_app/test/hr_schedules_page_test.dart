import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/hr/schedules/domain/hr_schedule.dart';
import 'package:admin_app/features/hr/schedules/domain/hr_schedule_repository.dart';
import 'package:admin_app/features/hr/schedules/presentation/hr_schedules_cubit.dart';
import 'package:admin_app/features/hr/schedules/presentation/hr_schedules_page.dart';
import 'package:admin_app/features/hr/schedules/presentation/hr_recurring_schedule_dialog.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'hr_compact_layout_support.dart';

class _FakeScheduleRepository
    implements
        HrScheduleRepository,
        HrWeeklyRestAuditRepository,
        HrArticle105Repository,
        HrArticle106Repository,
        HrOvertimeAssignmentRepository {
  _FakeScheduleRepository({
    this.schedules = const [],
    this.rejectWeeklyRest = false,
    this.restViolations = const [],
    this.alerts = const [],
    this.breakViolations = const [],
    this.actualWorkHoursAudit = const HrActualWorkHoursAudit(),
  });

  final List<HrSchedule> schedules;
  final bool rejectWeeklyRest;
  final List<HrWeeklyRestViolation> restViolations;
  final List<HrStaffAlert> alerts;
  final List<HrActualBreakViolation> breakViolations;
  final HrActualWorkHoursAudit actualWorkHoursAudit;
  final List<HrWeeklyRestSubstitutionNotice> restSubstitutions = [];
  String? reviewedNote;
  String? readAlertId;
  int? recordedAlternativeWeekday;
  String? endedSubstitutionId;
  HrWeeklyRestAccumulationApproval? recordedArticle105;
  HrArticle106Evidence? recordedArticle106;
  String? recordedOvertimeAssignmentStaffId;
  String? recordedOvertimeAssignmentBranchId;
  double? recordedOvertimeAssignmentHours;

  @override
  Future<List<HrStaffAlert>> loadStaffAlerts() async => alerts;

  @override
  Future<bool> markStaffAlertRead(String alertId, {bool isRead = true}) async {
    readAlertId = alertId;
    return true;
  }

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
  Future<List<HrWeeklyRestViolation>> loadWeeklyRestViolations({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => restViolations;

  @override
  Future<List<HrActualBreakViolation>> loadActualBreakViolations({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => breakViolations;

  @override
  Future<HrActualWorkHoursAudit> loadActualWorkHoursAudit({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => actualWorkHoursAudit;

  @override
  Future<Map<String, dynamic>> reviewWeeklyRest({
    required String staffId,
    required DateTime weekStart,
    required String note,
  }) async {
    reviewedNote = note;
    return {
      'staff_id': staffId,
      'week_start': weekStart.toIso8601String().substring(0, 10),
      'reviewed_at': '2026-12-31T12:00:00Z',
      'reviewed_by_name': 'Manager',
      'review_note': note,
    };
  }

  @override
  Future<List<HrWeeklyRestSubstitutionNotice>> loadWeeklyRestSubstitutions({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => restSubstitutions;

  @override
  Future<List<HrWeeklyRestNoticeDocument>> loadWeeklyRestNoticeDocuments(
    String staffId,
  ) async => const [
    HrWeeklyRestNoticeDocument(id: 'notice-doc', title: 'Labour Office notice'),
  ];

  @override
  Future<HrWeeklyRestSubstitutionNotice> recordWeeklyRestSubstitution({
    required String staffId,
    required String branchId,
    required int alternativeWeekday,
    required DateTime effectiveFrom,
    DateTime? effectiveUntil,
    required DateTime notifiedOn,
    required String noticeReference,
    required String noticeDocumentId,
  }) async {
    recordedAlternativeWeekday = alternativeWeekday;
    final notice = HrWeeklyRestSubstitutionNotice(
      id: 'sub-1',
      staffId: staffId,
      staffName: 'Employee',
      branchId: branchId,
      alternativeWeekday: alternativeWeekday,
      effectiveFrom: effectiveFrom,
      effectiveUntil: effectiveUntil,
      labourOfficeNotifiedOn: notifiedOn,
      labourOfficeReference: noticeReference,
    );
    return notice;
  }

  @override
  Future<DateTime> endWeeklyRestSubstitution({
    required String noticeId,
    required DateTime effectiveUntil,
  }) async {
    endedSubstitutionId = noticeId;
    return effectiveUntil;
  }

  @override
  Future<List<HrWeeklyRestAccumulationApproval>> loadArticle105Approvals({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => recordedArticle105 == null ? const [] : [recordedArticle105!];

  @override
  Future<List<HrWeeklyRestAccumulationDocument>> loadArticle105Documents(
    String staffId,
  ) async => const [
    HrWeeklyRestAccumulationDocument(
      id: 'agreement-doc',
      title: 'Worker agreement',
      documentKey: 'weekly_rest_accumulation_worker_agreement',
    ),
    HrWeeklyRestAccumulationDocument(
      id: 'ministry-doc',
      title: 'Ministry approval',
      documentKey: 'weekly_rest_accumulation_ministry_approval',
    ),
  ];

  @override
  Future<HrWeeklyRestAccumulationApproval> recordArticle105Approval({
    required String staffId,
    required String branchId,
    required DateTime from,
    required DateTime until,
    required DateTime arrivalAtNearestCity,
    required DateTime returnedToNearestCity,
    required String locality,
    required String agreementDocumentId,
    required String ministryDocumentId,
    required String ministryReference,
    required int accumulatedWeeks,
  }) async => recordedArticle105 = HrWeeklyRestAccumulationApproval(
    id: 'article105-1',
    staffId: staffId,
    staffName: 'Employee',
    branchId: branchId,
    from: from,
    until: until,
    arrivalAtNearestCity: arrivalAtNearestCity,
    returnedToNearestCity: returnedToNearestCity,
    locality: locality,
    ministryReference: ministryReference,
    accumulatedWeeks: accumulatedWeeks,
  );

  @override
  Future<List<HrArticle106Evidence>> loadArticle106Evidence({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => recordedArticle106 == null ? const [] : [recordedArticle106!];

  @override
  Future<List<HrArticle106Document>> loadArticle106Documents(
    String staffId,
  ) async => const [
    HrArticle106Document(
      id: 'annual-case-doc',
      title: 'Annual operations evidence',
      documentKey: 'article106_annual_operations',
    ),
    HrArticle106Document(
      id: 'season-case-doc',
      title: 'Seasonal approval evidence',
      documentKey: 'article106_seasonal_event',
    ),
  ];

  @override
  Future<HrArticle106Evidence> recordArticle106Evidence({
    required String staffId,
    required String branchId,
    required String caseType,
    required DateTime from,
    required DateTime until,
    required int days,
    required String documentId,
    required String reference,
    required String reason,
  }) async => recordedArticle106 = HrArticle106Evidence(
    id: 'article106-1',
    staffId: staffId,
    staffName: 'Employee',
    branchId: branchId,
    caseType: caseType,
    from: from,
    until: until,
    days: days,
    reference: reference,
    reason: reason,
  );

  @override
  Future<void> saveSchedule({
    required String staffId,
    required String branchId,
    required DateTime start,
    required DateTime end,
    required int breakMinutes,
    required String status,
    required String note,
    bool applyRamadanLimit = false,
    String ramadanWorkHourStandard = 'daily',
    String? id,
  }) async {
    if (rejectWeeklyRest && status == 'published') {
      throw const PostgrestException(
        message: 'published schedules must leave at least 24 consecutive hours of weekly rest',
        code: '23514',
      );
    }
  }

  @override
  Future<void> issueOvertimeAssignment({
    required String staffId,
    required String branchId,
    required DateTime workDate,
    required double plannedHours,
    required String reason,
  }) async {
    recordedOvertimeAssignmentStaffId = staffId;
    recordedOvertimeAssignmentBranchId = branchId;
    recordedOvertimeAssignmentHours = plannedHours;
  }

  @override
  Future<void> setStatus(String id, String status) async {}
}

void main() {
  testWidgets(
    'manager records a Friday substitute with employee-file evidence',
    (tester) async {
      useHrCompactViewport(tester);
      final repository = _FakeScheduleRepository();
      final cubit = HrSchedulesCubit(repository: repository);
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrSchedulesPage(
            canManage: true,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final substitutionAction = find.byTooltip(
        S.hrWeeklyRestSubstitutionAction,
        skipOffstage: false,
      );
      await tester.dragFrom(const Offset(190, 780), const Offset(0, -650));
      await tester.pumpAndSettle();
      await tester.tap(substitutionAction);
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.hrWeeklyRestSubstitutionAction).last);
      await tester.pumpAndSettle();

      final employeeField = find
          .byWidgetPredicate(
            (widget) => widget is DropdownButtonFormField<String>,
          )
          .first;
      await tester.tap(employeeField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Employee').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, S.hrWeeklyRestSubstitutionReference),
        'MOHR-REF-1',
      );
      final religiousDuty = find.byType(Checkbox);
      await tester.ensureVisible(religiousDuty);
      await tester.pumpAndSettle();
      await tester.tap(religiousDuty);
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.hrWeeklyRestSubstitutionSave));
      await tester.pumpAndSettle();

      expect(repository.recordedAlternativeWeekday, 6);
      expect(cubit.state.weeklyRestSubstitutions, hasLength(1));
      expect(find.text(S.hrWeeklyRestSubstitutionSaved), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      final endAction = find.text(S.hrWeeklyRestSubstitutionEndAction);
      await tester.dragFrom(const Offset(190, 780), const Offset(0, -650));
      await tester.pumpAndSettle();
      final endButton = find.ancestor(
        of: endAction,
        matching: find.byType(TextButton),
      );
      await tester.ensureVisible(endButton);
      await tester.pumpAndSettle();
      await tester.tap(endButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.hrWeeklyRestSubstitutionEndAction).last);
      await tester.pumpAndSettle();
      expect(repository.endedSubstitutionId, 'sub-1');
      expect(
        cubit.state.weeklyRestSubstitutions.single.effectiveUntil,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
      await cubit.close();
    },
  );

  testWidgets('manager records scoped Article 105 approval evidence', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final repository = _FakeScheduleRepository();
    final cubit = HrSchedulesCubit(repository: repository);
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSchedulesPage(canManage: true, canReadEmployees: true, cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(190, 780), const Offset(0, -650));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byTooltip(S.hrWeeklyRestSubstitutionAction, skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Article 105 approval').last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'The server converts them using the HR business time zone.',
      ),
      findsOneWidget,
    );
    final employeeField = find
        .byWidgetPredicate(
          (widget) => widget is DropdownButtonFormField<String>,
        )
        .first;
    await tester.ensureVisible(employeeField);
    await tester.pumpAndSettle();
    await tester.tap(employeeField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Employee').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Remote locality'),
      'Northern site',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Ministry approval reference'),
      'MOHR-105-01',
    );
    final condition = find.byType(CheckboxListTile).last;
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -320),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(condition);
    await tester.pumpAndSettle();
    await tester.tap(condition);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save evidence'));
    await tester.pumpAndSettle();
    expect(repository.recordedArticle105?.ministryReference, 'MOHR-105-01');
    expect(
      repository.recordedArticle105?.returnedToNearestCity.isAfter(
        repository.recordedArticle105!.arrivalAtNearestCity,
      ),
      isTrue,
    );
    expect(
      find.textContaining('Arrival at nearest city with transport'),
      findsOneWidget,
    );
    expect(cubit.state.article105Approvals, hasLength(1));
    expect(find.text('Article 105 evidence recorded'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('manager issues an employee-directed overtime assignment', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final repository = _FakeScheduleRepository();
    final cubit = HrSchedulesCubit(repository: repository);
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSchedulesPage(canManage: true, canReadEmployees: true, cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(190, 780), const Offset(0, -650));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byTooltip(S.hrWeeklyRestSubstitutionAction, skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.hrOvertimeAssignmentAction).last);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Employee').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, S.hrOvertimeAssignmentHours),
      '2.5',
    );
    await tester.enterText(
      find.widgetWithText(TextField, S.hrOvertimeAssignmentReason),
      'Cover evening rush',
    );
    await tester.ensureVisible(find.text(S.hrOvertimeAssignmentAction).last);
    await tester.tap(find.text(S.hrOvertimeAssignmentAction).last);
    await tester.pumpAndSettle();

    expect(repository.recordedOvertimeAssignmentStaffId, 'staff-1');
    expect(repository.recordedOvertimeAssignmentBranchId, 'branch-1');
    expect(repository.recordedOvertimeAssignmentHours, 2.5);
    expect(find.text(S.hrOvertimeAssignmentSaved), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('manager records a scoped Article 106 annual case', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final repository = _FakeScheduleRepository();
    final cubit = HrSchedulesCubit(repository: repository);
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSchedulesPage(canManage: true, canReadEmployees: true, cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(190, 780), const Offset(0, -650));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byTooltip(S.hrWeeklyRestSubstitutionAction, skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Article 106 case').last);
    await tester.pumpAndSettle();
    final dropdowns = find.byWidgetPredicate(
      (w) => w is DropdownButtonFormField<String>,
    );
    await tester.ensureVisible(dropdowns.first);
    await tester.pumpAndSettle();
    await tester.tap(dropdowns.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Employee').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Exception days requested'),
      '5',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Case or decision reference'),
      'CASE-106-1',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Case reason'),
      'Annual inventory and closing work',
    );
    final docField = dropdowns.last;
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -320),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(docField);
    await tester.pumpAndSettle();
    await tester.tap(docField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annual operations evidence').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save evidence'));
    await tester.pumpAndSettle();
    expect(repository.recordedArticle106?.caseType, 'annual_operations');
    expect(cubit.state.article106Evidence, hasLength(1));
    expect(find.text('Article 106 evidence recorded'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  test('scope loss clears cached weekly-rest evidence from state', () async {
    final repository = _FakeScheduleRepository();
    await repository.recordArticle105Approval(
      staffId: 'staff-1',
      branchId: 'branch-1',
      from: DateTime(2027, 1, 1),
      until: DateTime(2027, 1, 7),
      arrivalAtNearestCity: DateTime(2027, 1, 1, 9),
      returnedToNearestCity: DateTime(2027, 1, 7, 17),
      locality: 'Remote locality',
      agreementDocumentId: 'agreement-doc',
      ministryDocumentId: 'ministry-doc',
      ministryReference: 'MOHR-105-01',
      accumulatedWeeks: 1,
    );
    final cubit = HrSchedulesCubit(repository: repository);
    await cubit.load(
      from: DateTime(2027, 1, 1),
      to: DateTime(2027, 1, 14),
      canReadEmployees: true,
      canManage: true,
    );
    expect(cubit.state.article105Approvals, hasLength(1));
    await cubit.load(
      from: DateTime(2027, 1, 1),
      to: DateTime(2027, 1, 14),
      canReadEmployees: false,
      canManage: false,
    );
    expect(cubit.state.article105Approvals, isEmpty);
    expect(cubit.state.weeklyRestSubstitutions, isEmpty);
    await cubit.close();
  });

  test('schedule response parses server-planned break intervals', () {
    final schedule = HrSchedule.fromJson({
      'id': 'shift-1',
      'staff_id': 'staff-1',
      'staff_name': 'Employee',
      'branch_id': 'branch-1',
      'scheduled_start': '2026-12-21T08:00:00Z',
      'scheduled_end': '2026-12-21T20:00:00Z',
      'break_minutes': 60,
      'break_segments': [
        {'offset_minutes': 300, 'duration_minutes': 30},
        {'offset_minutes': 630, 'duration_minutes': 30},
      ],
    });
    expect(schedule.breakSegments, hasLength(2));
    expect(schedule.breakSegments.last.offsetMinutes, 630);
    expect(schedule.breakSegments.last.durationMinutes, 30);
  });

  testWidgets(
    'weekly rest inbox shows actionable alert and removes it after read',
    (tester) async {
      useHrCompactViewport(tester);
      final repository = _FakeScheduleRepository(
        alerts: [
          HrStaffAlert(
            id: 'alert-1',
            staffName: 'Employee',
            weekStart: DateTime(2026, 12, 21),
            titleAr: 'مراجعة مطلوبة',
            titleEn: 'Review needed',
            bodyAr: 'لم يتم العثور على راحة أسبوعية.',
            bodyEn: 'No weekly rest interval was found.',
          ),
        ],
      );
      final cubit = HrSchedulesCubit(repository: repository);
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrSchedulesPage(
            canManage: false,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(S.hrWeeklyRestAlertsTitle), findsOneWidget);
      expect(find.text('Review needed'), findsOneWidget);
      await tester.ensureVisible(find.text(S.hrStaffAlertMarkRead));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.hrStaffAlertMarkRead));
      await tester.pumpAndSettle();
      expect(repository.readAlertId, 'alert-1');
      expect(find.text('Review needed'), findsNothing);
      expect(tester.takeException(), isNull);
      await cubit.close();
    },
  );

  testWidgets(
    'actual weekly rest violations are visible with review guidance',
    (tester) async {
      useHrCompactViewport(tester);
      final cubit = HrSchedulesCubit(
        repository: _FakeScheduleRepository(
          restViolations: [
            HrWeeklyRestViolation(
              staffId: 'staff-1',
              staffName: 'Employee',
              weekStart: DateTime(2026, 12, 21),
            ),
          ],
        ),
      );
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrSchedulesPage(
            canManage: false,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(S.hrWeeklyRestViolationTitle), findsOneWidget);
      expect(
        find.text(
          S.hrWeeklyRestViolationMessage(
            'Employee',
            localizeDigits('2026-12-21'),
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await cubit.close();
    },
  );

  testWidgets('manager can record and see a weekly rest review', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final repository = _FakeScheduleRepository(
      restViolations: [
        HrWeeklyRestViolation(
          staffId: 'staff-1',
          staffName: 'Employee',
          weekStart: DateTime(2026, 12, 21),
        ),
      ],
    );
    final cubit = HrSchedulesCubit(repository: repository);
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSchedulesPage(canManage: true, canReadEmployees: true, cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();
    expect(cubit.state.weeklyRestViolations, hasLength(1));
    await tester.scrollUntilVisible(
      find.text(S.hrWeeklyRestReviewAction),
      180,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.hrWeeklyRestReviewAction));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'Reviewed time entries and spoke with the branch manager.',
    );
    await tester.tap(find.text(S.hrWeeklyRestReviewAction).last);
    await tester.pumpAndSettle();
    expect(repository.reviewedNote, contains('Reviewed time entries'));
    expect(
      find.textContaining('Reviewed by Manager: Reviewed time entries'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('actual break audit shows reason and review context', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final cubit = HrSchedulesCubit(
      repository: _FakeScheduleRepository(
        breakViolations: [
          HrActualBreakViolation(
            sessionId: 'session-1',
            staffId: 'staff-1',
            staffName: 'Employee',
            workDate: DateTime(2026, 12, 30),
            reasonCode: 'required_break_under_thirty_minutes',
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSchedulesPage(canManage: false, canReadEmployees: true, cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(S.hrActualBreakAuditTitle), findsOneWidget);
    expect(cubit.state.actualBreakViolations, hasLength(1));
    final auditMessage = S.hrActualBreakAuditMessage(
      'Employee',
      localizeDigits('2026-12-30'),
      S.hrActualBreakReason('required_break_under_thirty_minutes'),
    );
    expect(auditMessage, contains('Employee'));
    expect(
      auditMessage,
      contains(S.hrActualBreakReason('required_break_under_thirty_minutes')),
    );
    expect(auditMessage, contains('not a legal finding'));
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('actual work-hour audit shows scoped recorded overages', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final cubit = HrSchedulesCubit(
      repository: _FakeScheduleRepository(
        actualWorkHoursAudit: HrActualWorkHoursAudit(
          configured: true,
          basis: 'daily',
          overages: [
            HrActualWorkHourOverage(
              staffId: 'staff-1',
              staffName: 'Employee',
              periodStart: DateTime(2027, 2, 1),
              basis: 'daily',
              recordedMinutes: 510,
              limitMinutes: 480,
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSchedulesPage(canManage: false, canReadEmployees: true, cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(S.hrActualWorkHoursAuditTitle), findsOneWidget);
    expect(cubit.state.actualWorkHoursAudit.overages, hasLength(1));
    await tester.ensureVisible(find.text(S.hrActualWorkHoursAuditTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.hrActualWorkHoursAuditTitle));
    await tester.pumpAndSettle();
    expect(find.textContaining('Employee'), findsOneWidget);
    expect(find.text(S.hrActualWorkHoursScopeNote), findsOneWidget);
    expect(
      S.hrActualWorkHoursOverage('Employee', '2027-02-01', 510, 480, 'daily'),
      contains('8.50h recorded against the 8h basis'),
    );
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('expanded actual work-hour review fits a desktop schedule page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cubit = HrSchedulesCubit(
      repository: _FakeScheduleRepository(
        actualWorkHoursAudit: HrActualWorkHoursAudit(
          configured: true,
          basis: 'weekly',
          overages: [
            HrActualWorkHourOverage(
              staffId: 'staff-1',
              staffName: 'Employee',
              periodStart: DateTime(2027, 2, 1),
              basis: 'weekly',
              recordedMinutes: 3000,
              limitMinutes: 2880,
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSchedulesPage(canManage: false, canReadEmployees: true, cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();
    final title = find.text(S.hrActualWorkHoursAuditTitle);
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.textContaining('Employee'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  test(
    'weekly rest rejection gives an actionable localized explanation',
    () async {
      final cubit = HrSchedulesCubit(
        repository: _FakeScheduleRepository(rejectWeeklyRest: true),
      );
      await cubit.save(
        staffId: 'staff-1',
        branchId: 'branch-1',
        start: DateTime(2026, 12, 28, 9),
        end: DateTime(2026, 12, 28, 17),
        breakMinutes: 30,
        status: 'published',
        note: '',
        from: DateTime(2026, 12, 28),
        to: DateTime(2027, 1, 3),
        canReadEmployees: true,
      );
      expect(cubit.state.error, S.hrScheduleWeeklyRestRequired);
      await cubit.close();
    },
  );

  testWidgets('one-off schedule editor exposes explicit Ramadan limit choice', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final cubit = HrSchedulesCubit(repository: _FakeScheduleRepository());
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrSchedulesPage(canManage: true, canReadEmployees: true, cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(S.hrCreateOneOffShift));
    await tester.tap(find.text(S.hrCreateOneOffShift));
    await tester.pumpAndSettle();

    expect(find.text(S.hrApplyRamadanLimit), findsOneWidget);
    expect(find.text(S.hrApplyRamadanLimitHelp), findsOneWidget);
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -420),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.hrApplyRamadanLimit));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(S.hrRamadanDailyStandard));
    expect(find.text(S.hrRamadanDailyStandard), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(S.cancel));
    await tester.pumpAndSettle();
    await cubit.close();
  });

  testWidgets(
    'recurring schedule editor exposes explicit Ramadan limit choice',
    (tester) async {
      useHrCompactViewport(tester);
      await tester.pumpWidget(hrCompactRtlTestApp(const SizedBox()));
      showHrRecurringScheduleDialog(
        context: tester.element(find.byType(SizedBox)),
        branches: const [HrScheduleBranch('branch-1', 'الفرع', 'Branch')],
        employees: const [HrScheduleEmployee('staff-1', 'Employee')],
        templates: const [
          HrShiftTemplate(
            id: 'template-1',
            name: 'Day',
            startMinute: 480,
            endMinute: 840,
            breakMinutes: 0,
            weekdays: [1, 2, 3, 4, 5],
            branchId: 'branch-1',
          ),
        ],
        initialBranchId: 'branch-1',
        initialFrom: DateTime(2026, 3, 2),
        initialTo: DateTime(2026, 3, 8),
      );
      await tester.pumpAndSettle();

      expect(find.text(S.hrApplyRamadanLimit), findsOneWidget);
      expect(find.text(S.hrApplyRamadanLimitHelp), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(S.hrApplyRamadanLimit),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(S.hrApplyRamadanLimit));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(S.hrRamadanDailyStandard));
      expect(find.text(S.hrRamadanDailyStandard), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(S.cancel));
      await tester.pumpAndSettle();
    },
  );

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
            ramadanLimitApplies: true,
            ramadanWorkHourStandard: 'weekly',
            breakSegments: const [
              HrScheduleBreakSegment(offsetMinutes: 300, durationMinutes: 30),
            ],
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
    final employeeCardAction = find.ancestor(
      of: find.text('Employee'),
      matching: find.byType(InkWell),
    );
    await tester.ensureVisible(employeeCardAction);
    await tester.pumpAndSettle();
    await tester.tap(employeeCardAction);
    await tester.pumpAndSettle();
    expect(
      find.text(
        '${S.hrShiftStart}: 08:00  ·  ${S.hrShiftEnd}: 16:00  ·  ${S.hrBreakMinutes}: 30',
      ),
      findsNWidgets(2),
    );
    expect(find.text(S.hrScheduleLeaveConflict), findsOneWidget);
    expect(find.text(S.hrRamadanWeeklyStandard), findsOneWidget);
    expect(
      find.text(S.hrScheduleBreakPlan([S.hrScheduleBreakAt('13:00', 30)])),
      findsOneWidget,
    );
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
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(S.hrCreateOneOffShift), findsOneWidget);
    expect(find.text(S.hrWeeklyRestRule), findsOneWidget);
    await cubit.close();
  });

  testWidgets('schedule page meets contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      final cubit = HrSchedulesCubit(repository: _FakeScheduleRepository());
      addTearDown(cubit.close);
      final from = DateTime(2026, 12, 22);
      await cubit.load(
        from: from,
        to: from.add(const Duration(days: 13)),
        canReadEmployees: true,
      );
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrSchedulesPage(
            canManage: true,
            canReadEmployees: true,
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
}
