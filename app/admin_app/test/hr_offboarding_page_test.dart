import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';
import 'package:admin_app/features/hr/offboarding/domain/offboarding_models.dart';
import 'package:admin_app/features/hr/offboarding/domain/offboarding_repository.dart';
import 'package:admin_app/features/hr/offboarding/presentation/hr_offboarding_page.dart';
import 'package:admin_app/features/hr/offboarding/presentation/hr_offboarding_strings.dart';

import 'hr_compact_layout_support.dart';

void main() {
  testWidgets('termination and access suspension are separate actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeOffboardingRepository([
      _case('open-1', 'Open employee', 'open', accessStatus: 'pending'),
      _case('closed-1', 'Closed employee', 'closed', accessStatus: 'pending'),
    ]);
    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(
            body: HrOffboardingPage(
              canRead: true,
              canWrite: true,
              repository: repository,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open employee'));
    await tester.pumpAndSettle();
    expect(find.text(HrOffboardingStrings.finalize), findsOneWidget);
    expect(find.text(HrOffboardingStrings.suspendAccess), findsNothing);

    await tester.tap(find.text('Open employee'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Closed employee'));
    await tester.pumpAndSettle();
    expect(find.text(HrOffboardingStrings.finalize), findsNothing);
    expect(find.text(HrOffboardingStrings.suspendAccess), findsOneWidget);
  });

  testWidgets('read-only access can review cases but has no mutation actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeOffboardingRepository([
      _case('open-1', 'Open employee', 'open', accessStatus: 'pending'),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrOffboardingPage(
            canRead: true,
            canWrite: false,
            repository: repository,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open employee'));
    await tester.pumpAndSettle();

    expect(find.text(HrOffboardingStrings.start), findsNothing);
    expect(find.text(HrOffboardingStrings.cancelCase), findsNothing);
    expect(find.text(HrOffboardingStrings.finalize), findsNothing);
    expect(find.byTooltip(HrOffboardingStrings.assign), findsNothing);
  });

  testWidgets('without read permission the repository is not called', (
    tester,
  ) async {
    final repository = _FakeOffboardingRepository([]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrOffboardingPage(
            canRead: false,
            canWrite: true,
            repository: repository,
          ),
        ),
      ),
    );

    expect(find.text(HrOffboardingStrings.accessDenied), findsOneWidget);
    expect(repository.loadCalls, 0);
  });

  testWidgets('prepares itemized settlement from a sourced policy', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _FakeOffboardingRepository([
      HrOffboardingCase(
        caseId: 'open-settlement',
        staffId: 'staff-employee',
        staffName: 'Settlement employee',
        status: 'open',
        employmentStatus: 'active',
        viewerStaffId: 'checker',
        steps: [
          for (final code in const [
            'manager_review',
            'hr_review',
            'finance_review',
            'obligations',
            'final_settlement',
            'access_suspension',
          ])
            HrOffboardingStep(code: code, status: 'done', note: 'Checked'),
        ],
      ),
    ]);
    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(
            body: HrOffboardingPage(
              canRead: true,
              canWrite: true,
              repository: repository,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settlement employee'));
    await tester.pumpAndSettle();
    final prepare = find.byKey(
      const ValueKey('prepareSettlement-open-settlement'),
    );
    await tester.ensureVisible(prepare);
    await tester.pumpAndSettle();
    await tester.tap(prepare);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('settlementDescription-0')),
      'Documented company credit',
    );
    await tester.enterText(
      find.byKey(const ValueKey('settlementAmount-0')),
      '1250.00',
    );
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('saveSettlementDraft'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(repository.settlementPrepareCalls, 1);
    expect(repository.preparedItems?.single['kind'], 'credit');
    expect(repository.preparedItems?.single['amount'], 1250.0);
  });

  testWidgets('offboarding page fits compact RTL with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final repository = _FakeOffboardingRepository([]);
    await tester.pumpWidget(
      ToastificationWrapper(
        child: hrCompactRtlTestApp(
          HrOffboardingPage(
            canRead: true,
            canWrite: true,
            canPay: false,
            repository: repository,
          ),
          textScaler: const TextScaler.linear(2),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(HrOffboardingStrings.title), findsOneWidget);
  });

  testWidgets('offboarding page meets contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      final repository = _FakeOffboardingRepository([
        _case('open-1', 'Open employee', 'open', accessStatus: 'pending'),
      ]);
      await tester.pumpWidget(
        ToastificationWrapper(
          child: hrCompactRtlTestApp(
            HrOffboardingPage(
              canRead: true,
              canWrite: true,
              canPay: false,
              repository: repository,
            ),
            textScaler: const TextScaler.linear(2),
          ),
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

HrOffboardingCase _case(
  String id,
  String staffName,
  String status, {
  required String accessStatus,
}) => HrOffboardingCase(
  caseId: id,
  staffId: 'staff-$id',
  staffName: staffName,
  status: status,
  employmentStatus: status == 'closed' ? 'terminated' : 'active',
  lastWorkingOn: DateTime(2026, 12, 1),
  settlementNote: status == 'closed' ? 'Reviewed; signed memo FIN-12.' : '',
  viewerStaffId: 'reviewer',
  steps: [
    for (final code in const [
      'manager_review',
      'hr_review',
      'finance_review',
      'obligations',
      'final_settlement',
    ])
      HrOffboardingStep(
        code: code,
        status: code == 'final_settlement' ? 'done' : 'done',
        note: 'Reviewed.',
      ),
    HrOffboardingStep(code: 'access_suspension', status: accessStatus),
  ],
  settlements: status == 'open'
      ? const [
          HrEmployeeSettlement(
            id: 'settlement-1',
            version: 1,
            currencyCode: 'USD',
            items: <Map<String, dynamic>>[
              <String, dynamic>{
                'kind': 'credit',
                'description': 'Company item',
                'amount': 500,
              },
            ],
            totalCredits: 500,
            totalDeductions: 0,
            netAmount: 500,
            note: '',
            status: 'approved',
            preparedBy: 'maker',
            preparedByName: 'Maker',
            reviewedBy: 'reviewer',
            reviewedByName: 'Checker',
            reviewNote: '',
            paidByName: null,
            paidOn: null,
            paymentReference: '',
          ),
        ]
      : const [],
);

class _FakeOffboardingRepository implements HrOffboardingRepository {
  _FakeOffboardingRepository(this.cases);
  final List<HrOffboardingCase> cases;
  int loadCalls = 0;
  int settlementPrepareCalls = 0;
  List<Map<String, dynamic>>? preparedItems;

  @override
  Future<List<HrOffboardingCase>> loadCases() async {
    loadCalls++;
    return cases;
  }

  @override
  Future<List<HrOffboardingPerson>> loadPeople() async => const [
    HrOffboardingPerson(
      staffId: 'staff-1',
      name: 'New employee',
      email: 'new@example.com',
    ),
  ];

  @override
  Future<HrOffboardingCase> startCase({
    String staffId = '',
    DateTime? lastWorkingOn,
    String note = '',
  }) async => cases.first;

  @override
  Future<HrOffboardingCase> assignStep({
    required String caseId,
    required String code,
    String? ownerStaffId,
    DateTime? dueOn,
  }) async => cases.first;

  @override
  Future<HrOffboardingCase> setStep({
    required String caseId,
    required String code,
    required String status,
    String note = '',
  }) async => cases.first;

  @override
  Future<HrOffboardingCase> cancelCase({
    required String caseId,
    String note = '',
  }) async => cases.first;

  @override
  Future<HrOffboardingCase> finalizeCase({
    required String caseId,
    required DateTime terminatedOn,
    required String settlementNote,
  }) async => cases.first;

  @override
  Future<HrOffboardingCase> suspendAccess({
    required String caseId,
    String note = '',
  }) async => cases.first;

  @override
  Future<List<HrSettlementPolicyOption>> settlementPolicies(
    String caseId,
  ) async => const [
    HrSettlementPolicyOption(
      id: 'policy-1',
      version: 1,
      currencyCode: 'USD',
      ruleDescription: 'Manual company rule.',
      sourceReference: 'Policy section 1',
    ),
  ];

  @override
  Future<HrEmployeeSettlement> prepareSettlement({
    required String caseId,
    required String policyId,
    required List<Map<String, dynamic>> items,
    String note = '',
  }) async {
    settlementPrepareCalls++;
    preparedItems = items;
    return const HrEmployeeSettlement(
      id: 'prepared-statement',
      version: 1,
      currencyCode: 'USD',
      items: [],
      totalCredits: 0,
      totalDeductions: 0,
      netAmount: 0,
      note: '',
      status: 'draft',
      preparedBy: 'maker',
      preparedByName: 'Maker',
      reviewedBy: null,
      reviewedByName: null,
      reviewNote: '',
      paidByName: null,
      paidOn: null,
      paymentReference: '',
    );
  }

  @override
  Future<HrEmployeeSettlement> reviewSettlement({
    required String settlementId,
    required bool approve,
    String note = '',
  }) async => cases.first.settlements.first;

  @override
  Future<HrEmployeeSettlement> paySettlement({
    required String settlementId,
    required DateTime paidOn,
    required String paymentReference,
  }) async => cases.first.settlements.first;
}
