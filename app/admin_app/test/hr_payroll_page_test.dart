import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/hr/payroll/domain/hr_payroll_models.dart';
import 'package:admin_app/features/hr/payroll/domain/hr_payroll_repository.dart';
import 'package:admin_app/features/hr/payroll/manager/hr_payroll_cubit.dart';
import 'package:admin_app/features/hr/payroll/presentation/hr_payroll_page.dart';
import 'package:admin_app/features/hr/payroll/presentation/hr_wps_profile_dialogs.dart';

import 'hr_compact_layout_support.dart';

class _FakePayrollRepository implements HrPayrollRepository {
  _FakePayrollRepository({
    this.previewEmployees = const [
      {'gross': 1000, 'net_preview': 950, 'attendance_deduction': 50},
    ],
    this.missingData = const [],
    this.attendanceHours = const [],
    this.runStatus = 'paid',
  });

  final List<HrJson> previewEmployees;
  final List<HrJson> missingData;
  final List<HrJson> attendanceHours;
  final String runStatus;
  String? requestedExport;
  int wpsReadinessRequests = 0;
  bool wpsAllBranchScope = true;
  int wpsEmployeeProfileLoads = 0;
  int wpsEmployeeProfileSaves = 0;
  int wpsEstablishmentProfileLoads = 0;
  int wpsEstablishmentProfileSaves = 0;
  bool attendanceReviewCurrent = false;
  int attendanceReviewWrites = 0;
  @override
  Future<HrJson> exportRun(String id) async {
    requestedExport = id;
    throw StateError('Permission revoked');
  }

  @override
  Future<HrJson> loadWpsReadiness(String id) async {
    wpsReadinessRequests++;
    return {
      'run_id': id,
      'company_profile_ready': true,
      'staff_count': 1,
      'missing_staff_profile_count': 0,
      'ready': true,
      'all_branch_scope': wpsAllBranchScope,
    };
  }

  @override
  Future<HrJson> generateWpsFile({
    required String runId,
    required String fileReference,
    required DateTime valueDate,
  }) async => {
    'run_id': runId,
    'file_reference': fileReference,
    'file_name': 'wps-$fileReference.txt',
    'content': '[DEST-ID]SABB',
  };

  @override
  Future<HrJson?> loadWpsEmployeeProfile(String staffId) async {
    wpsEmployeeProfileLoads++;
    return null;
  }

  @override
  Future<HrJson?> loadWpsEstablishmentProfile() async {
    wpsEstablishmentProfileLoads++;
    return null;
  }

  @override
  Future<void> saveWpsEmployeeProfile({
    required String staffId,
    required String bankCode,
    required String bankName,
    required String iban,
    required String legalName,
    required String idKind,
    required String idNumber,
  }) async {
    wpsEmployeeProfileSaves++;
  }

  @override
  Future<void> saveWpsEstablishmentProfile({
    required String bankDestinationCode,
    required String establishmentBankId,
    required String molEstablishmentId,
    required String bankIban,
  }) async {
    wpsEstablishmentProfileSaves++;
  }

  @override
  Future<List<HrPayrollRun>> loadRuns() async => [
    HrPayrollRun.fromJson({
      'run_id': 'run-1',
      'period_year': 2025,
      'period_month': 3,
      'status': 'calculated',
      'statement_count': 3,
      'total_gross': 12000,
      'total_deductions': 500,
      'total_net': 11500,
    }),
  ];

  @override
  Future<HrJson> loadRun(
    String id, {
    bool includeAttendanceReview = false,
  }) async => {
    'run_id': id,
    'period_year': 2025,
    'period_month': 3,
    'status': runStatus,
    'statement_count': 1,
    'total_gross': 1000,
    'total_deductions': 100,
    'total_net': 900,
    'statements': [
      {
        'statement_id': 'statement-1',
        'staff_id': 'staff-1',
        'staff_name': 'Test Employee',
        'employee_number': 'E-1',
        'basic_salary': 1000,
        'allowances_total': 0,
        'additions_total': 0,
        'attendance_deduction': 100,
        'advance_deduction': 0,
        'other_deductions': 0,
        'deductions_total': 100,
        'gross': 1000,
        'net': 900,
        'currency_code': 'SAR',
        'calculation_version': 'hr-1',
      },
    ],
    if (includeAttendanceReview)
      'attendance_review': {
        'reviewed': attendanceReviewWrites > 0,
        'current': attendanceReviewCurrent,
      },
  };

  @override
  Future<HrPayrollPreview> preview(
    int year,
    int month, {
    bool includeAttendanceData = true,
    bool includeAttendanceReview = true,
  }) async => HrPayrollPreview.fromJson({
    'period_year': year,
    'period_month': month,
    'employees': previewEmployees,
    'missing_data': missingData,
    'adjustments_due': [],
    'attendance_hours': {
      'employees': includeAttendanceData ? attendanceHours : const [],
    },
    'attendance_review': {
      if (includeAttendanceReview) ...{
        'reviewed': attendanceReviewWrites > 0,
        'current': attendanceReviewCurrent,
      },
    },
  });

  @override
  Future<HrJson> recordAttendanceReview(
    int year,
    int month,
    String note,
  ) async {
    attendanceReviewWrites++;
    attendanceReviewCurrent = true;
    return {'reviewed': true, 'current': true};
  }

  @override
  Future<void> generate(int year, int month, String? note) async {}
  @override
  Future<void> approve(String runId, String? note) async {}
  @override
  Future<void> markPaid(String runId, String? reference) async {}
  @override
  Future<void> cancel(String runId, String reason) async {}
  @override
  Future<void> closePeriod(String runId, String? note) async {}
  @override
  Future<void> correction({
    required String statementId,
    required String kind,
    required double amount,
    required String reason,
    DateTime? effectiveDate,
  }) async {}
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('shows company-wide monthly runs for payroll readers', (
    tester,
  ) async {
    final cubit = HrPayrollCubit(repository: _FakePayrollRepository());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: false,
            canApprove: false,
            canPay: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Payroll'), findsOneWidget);
    expect(find.text('March 2025'), findsOneWidget);
    expect(find.textContaining('11,500.00 SAR'), findsOneWidget);
    expect(find.text('Preview run'), findsNothing);
    await cubit.close();
  });

  testWidgets('payroll readers can inspect details without exporting', (
    tester,
  ) async {
    final cubit = HrPayrollCubit(repository: _FakePayrollRepository());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: false,
            canApprove: false,
            canPay: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('March 2025'));
    await tester.pumpAndSettle();

    expect(find.text('Export CSV'), findsNothing);
    expect(find.text('Test Employee'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('approver sees the attendance review gate before approval', (
    tester,
  ) async {
    final repo = _FakePayrollRepository(runStatus: 'calculated');
    final cubit = HrPayrollCubit(repository: repo);
    await cubit.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: false,
            canApprove: true,
            canPay: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('March 2025'));
    await tester.pumpAndSettle();
    expect(find.text('Approve'), findsNothing);
    expect(
      find.textContaining('current attendance-hours review is required'),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    repo.attendanceReviewCurrent = true;
    await tester.tap(find.text('March 2025'));
    await tester.pumpAndSettle();
    expect(find.text('Approve'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('export rechecks permission', (tester) async {
    final repo = _FakePayrollRepository();
    final cubit = HrPayrollCubit(repository: repo);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: true,
            canApprove: false,
            canPay: false,
            canExport: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('March 2025'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export CSV'));
    await tester.pumpAndSettle();
    expect(repo.requestedExport, 'run-1');
    await cubit.close();
  });

  testWidgets('WPS readiness is scoped to the WPS export permission', (
    tester,
  ) async {
    final repo = _FakePayrollRepository();
    repo.wpsAllBranchScope = false;
    final cubit = HrPayrollCubit(repository: repo);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: false,
            canApprove: false,
            canPay: false,
            canExportWps: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('March 2025'));
    await tester.pumpAndSettle();

    expect(find.text('WPS readiness'), findsOneWidget);
    await tester.tap(find.text('WPS readiness'));
    await tester.pumpAndSettle();
    expect(repo.wpsReadinessRequests, 1);
    expect(find.text('WPS profile readiness'), findsOneWidget);
    expect(find.textContaining('Missing employee profiles: 0'), findsOneWidget);
    expect(
      find.textContaining('bank must process and return its certified file'),
      findsOneWidget,
    );
    expect(find.text('Prepare bank file'), findsOneWidget);
    expect(
      find.textContaining(
        'Bank files require access to every establishment branch',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Prepare bank file'),
          )
          .onPressed,
      isNull,
    );
    await cubit.close();
  });

  testWidgets(
    'WPS bank profile controls stay hidden without WPS manage access',
    (tester) async {
      final cubit = HrPayrollCubit(repository: _FakePayrollRepository());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HrPayrollPage(
              cubit: cubit,
              canRead: true,
              canPrepare: false,
              canApprove: false,
              canPay: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Establishment bank profile'), findsNothing);
      await tester.tap(find.text('March 2025'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.account_balance_wallet_outlined), findsNothing);
      await cubit.close();
    },
  );

  testWidgets('WPS managers can configure the establishment bank profile', (
    tester,
  ) async {
    final repo = _FakePayrollRepository();
    final cubit = HrPayrollCubit(repository: repo);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: false,
            canApprove: false,
            canPay: false,
            canManageWps: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Establishment bank profile'));
    await tester.pumpAndSettle();
    expect(repo.wpsEstablishmentProfileLoads, 1);
    await tester.enterText(find.byType(TextFormField).at(0), 'SAB');
    await tester.enterText(find.byType(TextFormField).at(1), 'bank-account-id');
    await tester.enterText(find.byType(TextFormField).at(2), '1-1-1');
    await tester.enterText(
      find.byType(TextFormField).at(3),
      'SA0380000000608010167519',
    );
    await tester.tap(find.text('Save details'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the four-letter SARIE bank code.'), findsOneWidget);
    expect(repo.wpsEstablishmentProfileSaves, 0);
    await tester.enterText(find.byType(TextFormField).at(0), 'SABB');
    await tester.tap(find.text('Save details'));
    await tester.pumpAndSettle();
    expect(repo.wpsEstablishmentProfileSaves, 1);
    await cubit.close();
  });

  testWidgets('WPS managers can configure a scoped employee payment profile', (
    tester,
  ) async {
    final repo = _FakePayrollRepository();
    final cubit = HrPayrollCubit(repository: repo);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: false,
            canApprove: false,
            canPay: false,
            canManageWps: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('March 2025'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.account_balance_wallet_outlined));
    await tester.pumpAndSettle();
    expect(repo.wpsEmployeeProfileLoads, 1);
    expect(find.text('Employee WPS details'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'SAB');
    await tester.enterText(find.byType(TextFormField).at(1), 'Synthetic Bank');
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'SA0380000000608010167527',
    );
    await tester.enterText(find.byType(TextFormField).at(3), 'Test Employee');
    await tester.enterText(find.byType(TextFormField).at(4), '1000000001');
    await tester.tap(find.text('Save details'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the four-letter SARIE bank code.'), findsOneWidget);
    expect(repo.wpsEmployeeProfileSaves, 0);
    await tester.enterText(find.byType(TextFormField).at(0), 'SABB');
    await tester.tap(find.text('Save details'));
    await tester.pumpAndSettle();
    expect(repo.wpsEmployeeProfileSaves, 1);
    await cubit.close();
  });

  test('payroll run and preview models read aggregate values', () {
    final run = HrPayrollRun.fromJson({
      'total_net': 123.45,
      'statement_count': 2,
    });
    final preview = HrPayrollPreview.fromJson({
      'employees': [
        {'net_preview': 50},
        {'net_preview': 75.25},
      ],
    });
    expect(run.net, 123.45);
    expect(run.count, 2);
    expect(preview.total('net_preview'), 125.25);
  });

  testWidgets('monthly preview shows actual hours and open attendance', (
    tester,
  ) async {
    final cubit = HrPayrollCubit(
      repository: _FakePayrollRepository(
        previewEmployees: const [
          {
            'staff_id': 'staff-1',
            'staff_name': 'Test Employee',
            'basic_salary': 1000,
            'attendance_deduction': 0,
            'advance_planned': 0,
            'net_preview': 1000,
          },
        ],
        attendanceHours: const [
          {
            'staff_id': 'staff-1',
            'scheduled_minutes': 120,
            'actual_work_minutes': 90,
            'open_sessions': 1,
          },
        ],
      ),
    );
    await cubit.loadPreview();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: false,
            canApprove: false,
            canPay: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('1.50 / 2.00 h'), findsOneWidget);
    expect(find.textContaining('remain open'), findsOneWidget);
    expect(
      find.textContaining('do not automatically calculate overtime pay'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('monthly attendance hours fit compact Arabic payroll preview', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrPayrollCubit(
      repository: _FakePayrollRepository(
        previewEmployees: const [
          {
            'staff_id': 'staff-1',
            'staff_name': 'Ahmed',
            'basic_salary': 5000,
            'attendance_deduction': 0,
            'advance_planned': 0,
            'net_preview': 5000,
          },
        ],
        attendanceHours: const [
          {
            'staff_id': 'staff-1',
            'scheduled_minutes': 960,
            'actual_work_minutes': 990,
            'open_sessions': 0,
          },
        ],
      ),
    );
    await cubit.loadPreview();
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrPayrollPage(
          cubit: cubit,
          canRead: true,
          canPrepare: false,
          canApprove: false,
          canPay: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Ahmed'), 200);
    await tester.pumpAndSettle();
    expect(find.textContaining(localizeDigits('16.50')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets(
    'payroll manager records a review for the current hours snapshot',
    (tester) async {
      final repo = _FakePayrollRepository();
      final cubit = HrPayrollCubit(repository: repo);
      await cubit.loadPreview();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HrPayrollPage(
              cubit: cubit,
              canRead: true,
              canPrepare: true,
              canApprove: true,
              canPay: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Record review'), findsOneWidget);
      await tester.tap(find.text('Record review'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'Reviewed attendance and resolved the open session',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(repo.attendanceReviewWrites, 1);
      expect(cubit.state.preview?.attendanceReviewCurrent, isTrue);
      expect(find.text('Record review'), findsNothing);
      expect(tester.takeException(), isNull);
      await cubit.close();
    },
  );

  testWidgets('an ineligible employee has an actionable payroll explanation', (
    tester,
  ) async {
    final cubit = HrPayrollCubit(
      repository: _FakePayrollRepository(
        previewEmployees: const [],
        missingData: const [
          {'staff_name': 'Ahmed', 'reason': 'no employment record'},
        ],
      ),
    );
    await cubit.loadPreview();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: false,
            canApprove: false,
            canPay: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('No active employment record'), findsOneWidget);
    expect(find.textContaining('No eligible employees.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('payroll page fits compact RTL with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrPayrollCubit(repository: _FakePayrollRepository());
    await cubit.load();
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrPayrollPage(
          cubit: cubit,
          canRead: true,
          canPrepare: false,
          canApprove: false,
          canPay: false,
        ),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('الرواتب'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('payroll page meets contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      final cubit = HrPayrollCubit(repository: _FakePayrollRepository());
      addTearDown(cubit.close);
      await cubit.load();
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrPayrollPage(
            cubit: cubit,
            canRead: true,
            canPrepare: false,
            canApprove: false,
            canPay: false,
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

  testWidgets('establishment WPS form fits compact Arabic with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrPayrollCubit(repository: _FakePayrollRepository());
    await cubit.load();
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrPayrollPage(
          cubit: cubit,
          canRead: true,
          canPrepare: false,
          canApprove: false,
          canPay: false,
          canManageWps: true,
        ),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('بيانات المنشأة البنكية'));
    await tester.pumpAndSettle();

    expect(find.text('بيانات منشأة حماية الأجور'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('employee WPS form fits compact Arabic with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrPayrollCubit(repository: _FakePayrollRepository());
    await cubit.load();
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrPayrollPage(
          cubit: cubit,
          canRead: true,
          canPrepare: false,
          canApprove: false,
          canPay: false,
          canManageWps: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('مارس').first);
    await tester.pumpAndSettle();
    final employeeProfileButton = find.byIcon(
      Icons.account_balance_wallet_outlined,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(employeeProfileButton);
    await tester.pumpAndSettle();

    expect(find.text('بيانات حماية الأجور للموظف'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets('employee WPS profile dialog remains usable at 200% text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => HrWpsEmployeeProfileDialog(
                staffId: 'staff-1',
                load: (_) async => null,
                save: ({
                  required staffId,
                  required bankCode,
                  required bankName,
                  required iban,
                  required legalName,
                  required idKind,
                  required idNumber,
                }) async {},
              ),
            ),
            child: const Text('Open WPS profile'),
          ),
        ),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.tap(find.text('Open WPS profile'));
    await tester.pumpAndSettle();

    expect(find.text('بيانات حماية الأجور للموظف'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
