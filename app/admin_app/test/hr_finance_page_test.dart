import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/hr/finance/domain/models/hr_finance_models.dart';
import 'package:admin_app/features/hr/finance/domain/repositories/hr_finance_repository.dart';
import 'package:admin_app/features/hr/finance/presentation/hr_finance_strings.dart';
import 'package:admin_app/features/hr/finance/presentation/manager/hr_finance_cubit.dart';
import 'package:admin_app/features/hr/finance/presentation/pages/hr_finance_page.dart';

import 'hr_compact_layout_support.dart';

class _FinanceRepository implements HrFinanceRepository {
  _FinanceRepository({
    this.includeConsent = true,
    this.includeCourtJudgment = false,
    this.workerConsented = false,
  });

  final bool includeConsent;
  final bool includeCourtJudgment;
  final bool workerConsented;
  int advanceApprovals = 0;
  int adjustmentReviews = 0;
  int appealReviews = 0;
  String? savedConsentDocumentId;
  String? savedOvertimeWorkerConsentEventId;
  String? savedOvertimeAssignmentId;
  Map<String, Object?>? savedDamageReview;
  Map<String, Object?>? recordedNotice;
  final List<String> article91Events = [];
  Map<String, Object?>? savedCourtJudgment;
  Map<String, Object?>? savedRefundPayment;

  @override
  Future<List<HrAdvance>> loadAdvances() async => const [
    HrAdvance(
      id: 'adv-1',
      staffId: 'staff-1',
      staffName: 'Layla Ahmed',
      amount: 1000,
      installmentAmount: 250,
      settledAmount: 0,
      outstanding: 1000,
      currency: 'SAR',
      status: 'pending',
      reason: 'Emergency',
    ),
  ];

  @override
  Future<List<HrAdjustment>> loadAdjustments() async => [
    HrAdjustment(
      id: 'adj-3',
      staffId: 'staff-1',
      staffName: 'Layla Ahmed',
      kind: 'deduction',
      amount: 100,
      effectiveDate: '2026-12-20',
      reason: 'Cash discrepancy',
      status: 'approved',
      sourceType: 'cashier_discrepancy',
      claimed: false,
      appealId: 'appeal-1',
      appealStatus: 'pending_review',
      appealReason: 'I dispute the cash count.',
      courtJudgmentId: includeCourtJudgment ? 'court-1' : null,
      courtJudgmentDate: includeCourtJudgment ? '2026-12-29' : null,
      courtAwardAmount: includeCourtJudgment ? 50 : null,
      courtAmountWithheld: includeCourtJudgment ? 75 : null,
      courtRefundDue: includeCourtJudgment ? 25 : null,
      courtRefundPaid: includeCourtJudgment ? 10 : null,
      courtRefundDeadline: includeCourtJudgment ? '2027-01-05' : null,
      courtJudgmentNote: includeCourtJudgment ? 'Awarded SAR 50' : null,
    ),
    HrAdjustment(
      id: 'adj-1',
      staffId: 'staff-1',
      staffName: 'Layla Ahmed',
      kind: 'bonus',
      amount: 300,
      effectiveDate: '2026-11-01',
      reason: 'Performance',
      status: 'pending',
      sourceType: 'manual',
      claimed: false,
    ),
    HrAdjustment(
      id: 'adj-2',
      staffId: 'staff-1',
      staffName: 'Layla Ahmed',
      kind: 'allowance',
      amount: 100,
      effectiveDate: '2026-10-01',
      reason: 'Already snapshotted',
      status: 'approved',
      sourceType: 'manual',
      claimed: true,
    ),
  ];

  @override
  Future<List<HrDiscrepancy>> loadDiscrepancies() async => const [
    HrDiscrepancy(
      id: 'disc-1',
      branchId: 'branch-1',
      branchNameEn: 'Branch One',
      branchNameAr: 'الفرع الأول',
      drawerCashierId: 'staff-1',
      drawerCashierName: 'Layla Ahmed',
      attributedStaffId: 'staff-1',
      attributedStaffName: 'Layla Ahmed',
      amount: 100,
      signedVariance: -100,
      currency: 'SAR',
      status: 'confirmed',
      evidence: 'POS shift 44',
      reviewNote: '',
    ),
  ];
  @override
  Future<List<HrFinanceEmployee>> loadEmployees() async => const [
    HrFinanceEmployee(
      id: 'staff-1',
      name: 'Layla Ahmed',
      branchIds: ['branch-1'],
    ),
  ];
  @override
  Future<Map<String, dynamic>> loadOvertimeBasis(
    String staffId,
    String date,
  ) async => {
    'staff_id': staffId,
    'currency_code': 'SAR',
    'basic_salary': 4000,
    'effective_monthly_wage': 6000,
    'basic_hourly_rate': 16.666667,
    'effective_hourly_rate': 25,
    'overtime_hourly_rate': 33.333333,
  };
  @override
  Future<Map<String, dynamic>> loadOvertimeAnnualUsage(
    String staffId,
    int year,
  ) async => {
    'staff_id': staffId,
    'year': year,
    'used_hours': 718,
    'annual_limit_hours': 720,
    'remaining_hours': 2,
    if (workerConsented) 'overtime_worker_consent_event_id': 'worker-consent-1',
  };
  @override
  Future<List<Map<String, dynamic>>> loadOvertimeConsentDocuments(
    String staffId,
    String date,
  ) async => const [
    {'id': 'overtime-consent-1', 'title': 'Signed overtime consent'},
  ];
  @override
  Future<List<Map<String, dynamic>>> loadOvertimeAssignments(
    String staffId,
    String date,
  ) async => [
    {
      'id': 'assignment-1',
      'staff_id': staffId,
      'work_date': date,
      'planned_hours': 4,
      'reason': 'Approved shift cover',
    },
  ];
  @override
  Future<List<Map<String, dynamic>>> loadDeductionConsentDocuments(
    String staffId,
  ) async => includeConsent
      ? const [
          {'id': 'consent-1', 'title': 'Signed deduction consent'},
        ]
      : const [];
  @override
  Future<List<Map<String, dynamic>>> loadDamageEvidenceDocuments(
    String staffId,
  ) async => const [
    {'id': 'evidence-1', 'title': 'Incident evidence'},
  ];
  @override
  Future<List<Map<String, dynamic>>> loadArticle91NoticeDocuments(
    String staffId,
  ) async => const [
    {'id': 'notice-doc-1', 'title': 'Signed notice receipt'},
  ];
  @override
  Future<void> recordArticle91NoticeEvidence({
    required String discrepancyId,
    required String notifiedAt,
    required String deliveryMethod,
    required String deliveryDocumentId,
  }) async {
    article91Events.add('notice');
    recordedNotice = {
      'discrepancy_id': discrepancyId,
      'notified_at': notifiedAt,
      'method': deliveryMethod,
      'document_id': deliveryDocumentId,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> loadCourtJudgmentDocuments(
    String staffId,
  ) async => const [
    {'id': 'court-doc-1', 'title': 'Labor Court judgment'},
  ];
  @override
  Future<List<Map<String, dynamic>>> loadRefundPaymentDocuments(
    String staffId,
  ) async => const [
    {'id': 'refund-doc-1', 'title': 'Transfer receipt'},
  ];
  @override
  Future<bool> loadCashierDeductionEnabled() async => true;

  @override
  Future<void> reviewAdvance(
    String id,
    bool approve,
    double? installment,
    String? note,
  ) async {
    if (approve) advanceApprovals++;
  }

  @override
  Future<void> disburseAdvance(String id, String? note) async {}
  @override
  Future<void> cancelAdvance(String id, String? note) async {}
  @override
  Future<void> createAdjustment(
    String staffId,
    String kind,
    double amount,
    String reason,
    String? date, {
    String? consentDocumentId,
    String? overtimeWorkerConsentEventId,
    String? overtimeAssignmentId,
    double? quantity,
  }) async {
    savedConsentDocumentId = consentDocumentId;
    savedOvertimeWorkerConsentEventId = overtimeWorkerConsentEventId;
    savedOvertimeAssignmentId = overtimeAssignmentId;
    savedAdjustmentQuantity = quantity;
  }

  double? savedAdjustmentQuantity;

  @override
  Future<void> reviewAdjustment(String id, bool approve, String? note) async {
    adjustmentReviews++;
  }

  @override
  Future<void> reverseAdjustment(String id, String reason) async {}
  @override
  Future<void> reviewDamageDeductionAppeal(String appealId, String note) async {
    appealReviews++;
  }

  @override
  Future<void> recordDamageCourtJudgment({
    required String adjustmentId,
    required String judgmentDate,
    required double employerAwardAmount,
    required String judgmentDocumentId,
    required String note,
  }) async {
    savedCourtJudgment = {
      'adjustment_id': adjustmentId,
      'judgment_date': judgmentDate,
      'award': employerAwardAmount,
      'document': judgmentDocumentId,
      'note': note,
    };
  }

  @override
  Future<void> recordDamageRefundPayment({
    required String judgmentId,
    required double amount,
    required String paidOn,
    required String paymentDocumentId,
    required String note,
  }) async {
    savedRefundPayment = {
      'judgment_id': judgmentId,
      'amount': amount,
      'paid_on': paidOn,
      'document': paymentDocumentId,
      'note': note,
    };
  }

  @override
  Future<void> reviewDiscrepancy({
    required String id,
    required String action,
    String? note,
    String? evidence,
    String? attributedStaffId,
    double? deductionAmount,
    String? liabilityDocumentId,
    String? liabilityBasis,
    bool? thirdPartyFault,
    bool? forceMajeure,
    String? workerNotifiedAt,
  }) async {
    if (action == 'deduct') {
      article91Events.add('deduction');
      savedDamageReview = {
        'document_id': liabilityDocumentId,
        'basis': liabilityBasis,
        'third_party': thirdPartyFault,
        'force_majeure': forceMajeure,
        'notified_at': workerNotifiedAt,
        'evidence': evidence,
      };
    }
  }
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('finance reviewer can review a pending advance', (tester) async {
    final repository = _FinanceRepository();
    final cubit = HrFinanceCubit(repository: repository);
    await cubit.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrFinancePage(
            canManage: true,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Layla Ahmed'), findsWidgets);
    final approveButton = find.text(HrFinanceStrings.approve).first;
    await tester.ensureVisible(approveButton);
    await tester.pumpAndSettle();
    await tester.tap(approveButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, HrFinanceStrings.save));
    await tester.pumpAndSettle();

    expect(repository.advanceApprovals, 1);
    await cubit.close();
  });

  testWidgets(
    'finance reviewer records a court award from an employee document',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _FinanceRepository();
      final cubit = HrFinanceCubit(repository: repository);
      await cubit.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HrFinancePage(
              canManage: true,
              canReadEmployees: true,
              cubit: cubit,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Tab).at(1));
      await tester.pumpAndSettle();
      final record = find.text(HrFinanceStrings.recordCourtJudgment).first;
      await tester.ensureVisible(record);
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(find.text(HrFinanceStrings.courtJudgmentDocument), findsOneWidget);
      expect(find.text('Labor Court judgment'), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), '50');
      await tester.enterText(fields.at(2), 'Court awarded SAR 50');
      await tester.tap(
        find.widgetWithText(FilledButton, HrFinanceStrings.save),
      );
      await tester.pumpAndSettle();
      expect(repository.savedCourtJudgment, {
        'adjustment_id': 'adj-3',
        'judgment_date': isA<String>(),
        'award': 50,
        'document': 'court-doc-1',
        'note': 'Court awarded SAR 50',
      });
      await cubit.close();
    },
  );

  testWidgets('finance reviewer records only a documented refund transfer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _FinanceRepository(includeCourtJudgment: true);
    final cubit = HrFinanceCubit(repository: repository);
    await cubit.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrFinancePage(
            canManage: true,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Tab).at(1));
    await tester.pumpAndSettle();
    final record = find.text(HrFinanceStrings.recordRefundPayment).first;
    await tester.ensureVisible(record);
    await tester.tap(record);
    await tester.pumpAndSettle();
    expect(find.text('Transfer receipt'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '15');
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Bank transfer ref 88',
    );
    await tester.tap(find.widgetWithText(FilledButton, HrFinanceStrings.save));
    await tester.pumpAndSettle();
    expect(repository.savedRefundPayment, {
      'judgment_id': 'court-1',
      'amount': 15,
      'paid_on': isA<String>(),
      'document': 'refund-doc-1',
      'note': 'Bank transfer ref 88',
    });
    await cubit.close();
  });

  testWidgets(
    'overtime above annual default requires employee written consent',
    (tester) async {
      useHrCompactViewport(tester);
      AppLocale.instance.debugSet(AppLanguage.arabic);
      addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
      final repository = _FinanceRepository();
      final cubit = HrFinanceCubit(repository: repository);
      await cubit.load(loadEmployees: true);
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrFinancePage(canManage: true, canReadEmployees: true, cubit: cubit),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(HrFinanceStrings.create));
      await tester.pumpAndSettle();
      final dropdowns = find.byType(DropdownButtonFormField<String>);
      await tester.tap(dropdowns.at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Layla Ahmed').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text(HrFinanceStrings.overtime).last);
      await tester.pumpAndSettle();
      final assignment = find.byType(DropdownButtonFormField<String>).at(2);
      await tester.ensureVisible(assignment);
      await tester.tap(assignment);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Approved shift cover').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '3');
      await tester.pumpAndSettle();

      expect(
        find.text(HrFinanceStrings.overtimeConsentRequired),
        findsOneWidget,
      );
      expect(find.text(HrFinanceStrings.selectConsentDocument), findsOneWidget);
      final consentDropdown = find.byType(DropdownButtonFormField<String>).last;
      await tester.ensureVisible(consentDropdown);
      await tester.tap(consentDropdown);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Signed overtime consent').last);
      await tester.tap(find.text('Signed overtime consent').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).last,
        'Approved extra shift',
      );
      await tester.tap(
        find.widgetWithText(FilledButton, HrFinanceStrings.save),
      );
      await tester.pumpAndSettle();

      expect(repository.savedAdjustmentQuantity, 3);
      expect(repository.savedOvertimeAssignmentId, 'assignment-1');
      expect(repository.savedConsentDocumentId, 'overtime-consent-1');
      await cubit.close();
    },
  );

  testWidgets('links the worker own-account consent to the overtime request', (
    tester,
  ) async {
    final repository = _FinanceRepository(workerConsented: true);
    final cubit = HrFinanceCubit(repository: repository);
    await cubit.load(loadEmployees: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrFinancePage(
            canManage: true,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrFinanceStrings.create));
    await tester.pumpAndSettle();
    final dropdowns = find.byType(DropdownButtonFormField<String>);
    await tester.tap(dropdowns.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Layla Ahmed').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrFinanceStrings.overtime).last);
    await tester.pumpAndSettle();
    final assignment = find.byType(DropdownButtonFormField<String>).at(2);
    await tester.ensureVisible(assignment);
    await tester.tap(assignment);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Approved shift cover').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '3');
    await tester.pumpAndSettle();
    expect(
      find.text(HrFinanceStrings.overtimeWorkerConsentActive),
      findsOneWidget,
    );
    expect(find.text(HrFinanceStrings.selectConsentDocument), findsNothing);
    await tester.enterText(
      find.byType(TextFormField).last,
      'Requested by worker',
    );
    await tester.tap(find.widgetWithText(FilledButton, HrFinanceStrings.save));
    await tester.pumpAndSettle();

    expect(repository.savedOvertimeWorkerConsentEventId, 'worker-consent-1');
    expect(repository.savedConsentDocumentId, isNull);
    expect(repository.savedAdjustmentQuantity, 3);
    expect(repository.savedOvertimeAssignmentId, 'assignment-1');
    await cubit.close();
  });

  testWidgets('manual deductions require the employee written-consent file', (
    tester,
  ) async {
    final repository = _FinanceRepository();
    final cubit = HrFinanceCubit(repository: repository);
    await cubit.load(loadEmployees: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrFinancePage(
            canManage: true,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrFinanceStrings.create));
    await tester.pumpAndSettle();
    final dropdowns = find.byType(DropdownButtonFormField<String>);
    await tester.tap(dropdowns.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Layla Ahmed').last);
    await tester.pumpAndSettle();
    await tester.tap(dropdowns.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrFinanceStrings.deduction).last);
    await tester.pumpAndSettle();
    final consentDropdown = find.byType(DropdownButtonFormField<String>).last;
    await tester.tap(consentDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Signed deduction consent').last);
    await tester.pumpAndSettle();
    final textFields = find.byType(TextFormField);
    final amountField = textFields.at(0);
    final reasonField = textFields.last;
    await tester.enterText(amountField, '50');
    await tester.enterText(reasonField, 'Documented agreement');
    await tester.tap(find.widgetWithText(FilledButton, HrFinanceStrings.save));
    await tester.pumpAndSettle();

    expect(repository.savedConsentDocumentId, 'consent-1');
    await cubit.close();
  });

  testWidgets('Article 91 deduction records proof and notice before submit', (
    tester,
  ) async {
    final repository = _FinanceRepository();
    final cubit = HrFinanceCubit(repository: repository);
    await cubit.load(loadEmployees: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrFinancePage(
            canManage: true,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrFinanceStrings.discrepancies).last);
    await tester.pumpAndSettle();
    final deduct = find.text(HrFinanceStrings.deduct).last;
    await tester.ensureVisible(deduct);
    await tester.tap(deduct);
    await tester.pumpAndSettle();

    expect(find.text(HrFinanceStrings.liabilityBasis), findsOneWidget);
    expect(find.text(HrFinanceStrings.workerNotifiedAt), findsOneWidget);
    expect(find.text(HrFinanceStrings.article91NoticeHelp), findsOneWidget);
    expect(
      HrFinanceStrings.article91NoticeHelp,
      contains('does not calculate the grievance deadline'),
    );
    expect(
      find.text(HrFinanceStrings.article91EvidenceDocument),
      findsOneWidget,
    );
    expect(
      find.text(HrFinanceStrings.article91NoticeDeliveryMethod),
      findsOneWidget,
    );
    expect(
      find.text(HrFinanceStrings.article91NoticeDeliveryDocument),
      findsOneWidget,
    );
    expect(find.text(HrFinanceStrings.article91Evidence), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Incident evidence').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Signed notice receipt').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(CheckboxListTile).first);
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, HrFinanceStrings.save));
    await tester.pumpAndSettle();
    expect(repository.savedDamageReview, isNull);

    await tester.ensureVisible(find.byType(CheckboxListTile).first);
    await tester.tap(find.byType(CheckboxListTile).first);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), '2026-12-20');
    await tester.enterText(fields.at(2), 'In-person signed receipt');
    await tester.enterText(fields.at(3), 'Reviewed incident record');
    await tester.enterText(fields.at(4), 'POS shift 44 and camera clip 8');
    await tester.tap(find.widgetWithText(FilledButton, HrFinanceStrings.save));
    await tester.pumpAndSettle();
    expect(repository.savedDamageReview, {
      'document_id': 'evidence-1',
      'basis': 'worker_negligence',
      'third_party': false,
      'force_majeure': false,
      'notified_at': '2026-12-20',
      'evidence': 'POS shift 44 and camera clip 8',
    });
    expect(repository.recordedNotice, {
      'discrepancy_id': 'disc-1',
      'notified_at': '2026-12-20',
      'method': 'In-person signed receipt',
      'document_id': 'notice-doc-1',
    });
    expect(repository.article91Events, ['notice', 'deduction']);
    await cubit.close();
  });

  testWidgets('finance reviewer can close an employee damage appeal', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _FinanceRepository();
    final cubit = HrFinanceCubit(repository: repository);
    await cubit.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrFinancePage(
            canManage: true,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Tab).at(1));
    await tester.pumpAndSettle();
    final review = find.text(HrFinanceStrings.reviewWorkerAppeal).first;
    expect(review, findsOneWidget);
    await tester.tap(review);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'Reviewed the POS record.',
    );
    await tester.tap(find.widgetWithText(FilledButton, HrFinanceStrings.save));
    await tester.pumpAndSettle();
    expect(repository.appealReviews, 1);
    await cubit.close();
  });

  testWidgets('manual deduction cannot be submitted without a consent file', (
    tester,
  ) async {
    final repository = _FinanceRepository(includeConsent: false);
    final cubit = HrFinanceCubit(repository: repository);
    await cubit.load(loadEmployees: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrFinancePage(
            canManage: true,
            canReadEmployees: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrFinanceStrings.create));
    await tester.pumpAndSettle();
    final dropdowns = find.byType(DropdownButtonFormField<String>);
    await tester.tap(dropdowns.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Layla Ahmed').last);
    await tester.pumpAndSettle();
    await tester.tap(dropdowns.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrFinanceStrings.deduction).last);
    await tester.pumpAndSettle();
    expect(find.text(HrFinanceStrings.consentDocumentMissing), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, HrFinanceStrings.save));
    await tester.pumpAndSettle();
    expect(repository.savedConsentDocumentId, isNull);
    expect(find.text(HrFinanceStrings.required), findsWidgets);
    await cubit.close();
  });

  testWidgets('consent form remains usable in compact Arabic layout', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrFinanceCubit(repository: _FinanceRepository());
    await cubit.load(loadEmployees: true);
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrFinancePage(canManage: true, canReadEmployees: true, cubit: cubit),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    final create = find.text(HrFinanceStrings.create);
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    final dropdowns = find.byType(DropdownButtonFormField<String>);
    await tester.tap(dropdowns.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Layla Ahmed').last);
    await tester.pumpAndSettle();
    await tester.tap(dropdowns.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrFinanceStrings.deduction).last);
    await tester.pumpAndSettle();

    expect(find.text(HrFinanceStrings.selectConsentDocument), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });

  testWidgets(
    'finance actions are hidden without permission and claimed adjustments cannot reverse',
    (tester) async {
      final cubit = HrFinanceCubit(repository: _FinanceRepository());
      await cubit.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HrFinancePage(canManage: false, cubit: cubit)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(HrFinanceStrings.approve), findsNothing);
      expect(find.text(HrFinanceStrings.reverse), findsNothing);
      await tester.tap(find.widgetWithText(Tab, HrFinanceStrings.adjustments));
      await tester.pumpAndSettle();
      expect(find.text(HrFinanceStrings.reverse), findsNothing);
      await cubit.close();
    },
  );

  testWidgets(
    'the filter lives in the page header and follows the active tab',
    (tester) async {
      final cubit = HrFinanceCubit(repository: _FinanceRepository());
      await cubit.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HrFinancePage(canManage: true, cubit: cubit)),
        ),
      );
      await tester.pumpAndSettle();

      // زر التصفية في الترويسة بجانب العنوان، لا معلّقًا داخل المحتوى.
      final filterButton = find.text(S.filterAction);
      expect(filterButton, findsOneWidget);
      final filterTop = tester.getTopLeft(filterButton).dy;
      expect(
        filterTop,
        lessThan(tester.getTopLeft(find.byType(TabBar)).dy),
        reason: 'the filter button lives in the header, above the tabs',
      );

      // تبويب التسويات يغيّر خيارات الزر معه: خيار من قائمة التسويات فقط.
      await tester.tap(find.widgetWithText(Tab, HrFinanceStrings.adjustments));
      await tester.pumpAndSettle();
      await tester.tap(filterButton);
      await tester.pumpAndSettle();
      expect(
        find.text(HrFinanceStrings.statusName('reversed')),
        findsOneWidget,
      );
      await tester.tap(find.text(HrFinanceStrings.statusName('approved')).last);
      await tester.pumpAndSettle();

      // التصفية فعّالة: التسوية المعلّقة خرجت من القائمة والمعتمدة بقت.
      expect(find.text(HrFinanceStrings.statusName('pending')), findsNothing);
      expect(find.text(HrFinanceStrings.statusName('approved')), findsWidgets);
      await cubit.close();
    },
  );

  testWidgets('finance page fits compact RTL with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrFinanceCubit(repository: _FinanceRepository());
    await cubit.load();
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrFinancePage(canManage: true, cubit: cubit),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(HrFinanceStrings.title), findsOneWidget);
    await cubit.close();
  });

  testWidgets('finance page meets contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      AppLocale.instance.debugSet(AppLanguage.arabic);
      final cubit = HrFinanceCubit(repository: _FinanceRepository());
      addTearDown(cubit.close);
      await cubit.load();
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrFinancePage(canManage: true, cubit: cubit),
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
