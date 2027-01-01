import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/features/payments/data/tax_invoice_repository.dart';
import 'package:admin_app/features/payments/presentation/widgets/zatca_workspace_panel.dart';

class _WorkspaceRepository extends TaxInvoiceRepository {
  _WorkspaceRepository({required this.unit}) : super();

  final Map<String, dynamic>? unit;
  int retryCount = 0;
  int loadCount = 0;
  int subscriptionLoadCount = 0;
  int subscriptionPolicySaveCount = 0;
  int subscriptionPolicyApproveCount = 0;
  int subscriptionEventRetryCount = 0;
  String? registeredEnvironment;
  String? onboardedEnvironment;
  String? submittedOtp;
  String? boundDevice;
  bool includeSubscriptionWorkspace = false;
  Map<String, dynamic>? savedSubscriptionPolicy;
  String? advisorReference;
  String? approvedPolicyId;

  Map<String, dynamic> _branch() => {
    'id': 'branch-1',
    'code': 'BR-1',
    'name_ar': 'الرياض',
    'name_en': 'Riyadh',
    'legal_name': 'Coffee Company LLC',
    'vat_number': '310122393500003',
    'commercial_registration_number': '1010010000',
    'business_activity': 'Coffee shop',
    'address': 'Riyadh',
    'national_address': {
      'street': 'King Fahd Road',
      'district': 'Olaya',
      'city': 'Riyadh',
      'buildingNumber': '1234',
      'additionalNumber': '5678',
      'postalCode': '12345',
      'country': 'SA',
    },
    'unit': unit,
    'invoice_counts': {'pending': 1, 'reported': 1, 'cleared': 1, 'review': 0},
    'alerts': 0,
    'alert_details': <Object>[],
    'audit': <Object>[],
    'invoices': [
      {
        'id': 'invoice-1',
        'job_id': 'invoice-1',
        'invoice_id': 'invoice-1',
        'number': 'INV-1',
        'type': 'simplified',
        'issued_at': '2026-12-31T09:30:00Z',
        'status': 'review',
        'document_status': 'ready',
        'safe_retry': true,
        'has_signed_xml': true,
        'has_cleared_xml': false,
        'warnings': <Object>[],
        'errors': <Object>[],
      },
    ],
  };

  @override
  Future<List<Map<String, dynamic>>> loadZatcaWorkspace({
    String? branchId,
  }) async {
    loadCount++;
    return [_branch()];
  }

  @override
  Future<void> retryZatcaDocument(String id) async {
    retryCount++;
  }

  @override
  Future<Map<String, dynamic>> loadSubscriptionFiscalWorkspace(
    String branchId,
  ) async {
    subscriptionLoadCount++;
    if (!includeSubscriptionWorkspace) return const {};
    return {
      'plans': [
        {'id': 'plan-1', 'name_ar': 'باقة شهرية', 'name_en': 'Monthly plan'},
      ],
      'policies': savedSubscriptionPolicy == null
          ? const <Map<String, dynamic>>[]
          : [savedSubscriptionPolicy!],
      'events': [
        {
          'id': 'event-1',
          'event_kind': 'initial_purchase',
          'status': 'policy_pending',
          'environment': 'production',
          'error_code': 'subscription_tax_policy_pending',
        },
      ],
    };
  }

  @override
  Future<void> saveSubscriptionTaxPolicy({
    required String planId,
    required String branchId,
    required String environment,
    required String eventKind,
    required String categoryCode,
    required double rate,
    String? reasonCode,
    String? reasonText,
    required bool taxIncluded,
  }) async {
    subscriptionPolicySaveCount++;
    savedSubscriptionPolicy = {
      'id': 'policy-1',
      'plan_name_en': 'Monthly plan',
      'environment': environment,
      'event_kind': eventKind,
      'category_code': categoryCode,
      'rate': rate,
      'tax_included': taxIncluded,
      'approval_status': 'draft',
    };
  }

  @override
  Future<void> approveSubscriptionTaxPolicy({
    required String policyId,
    required String advisorApprovalReference,
  }) async {
    subscriptionPolicyApproveCount++;
    approvedPolicyId = policyId;
    advisorReference = advisorApprovalReference;
    savedSubscriptionPolicy = {
      ...?savedSubscriptionPolicy,
      'approval_status': 'approved',
    };
  }

  @override
  Future<void> retrySubscriptionFiscalEvent(String eventId) async {
    subscriptionEventRetryCount++;
  }

  @override
  Future<Map<String, dynamic>> zatcaDocument({
    required String jobId,
    required String variant,
  }) async => {'xml': '<Invoice>archived</Invoice>', 'variant': variant};

  @override
  Future<String> registerZatcaUnit({
    required String branchId,
    required String environment,
    required String commonName,
    required String serialNumber,
    required String organizationUnit,
    required String businessActivity,
  }) async {
    registeredEnvironment = environment;
    return 'unit-1';
  }

  @override
  Future<Map<String, dynamic>> onboardZatcaUnit({
    required String unitId,
    required String environment,
    required String otp,
    bool renew = false,
    String? productionConfirmation,
  }) async {
    onboardedEnvironment = environment;
    submittedOtp = otp;
    return {'status': 'onboarded', 'environment': environment, 'checks': []};
  }

  @override
  Future<void> bindZatcaDevice({
    required String unitId,
    required String reference,
    required String label,
  }) async {
    boundDevice = '$reference:$label';
  }
}

void main() {
  testWidgets('shows fiscal submissions and retries the same signed document', (
    tester,
  ) async {
    final repository = _WorkspaceRepository(
      unit: {
        'id': 'unit-1',
        'environment': 'simulation',
        'common_name': 'Central invoicing service',
        'serial_number': '1-coffee|2-model|3-01',
        'onboarding_status': 'onboarded',
        'certificate_status': 'valid',
        'certificate_expires_at': '2027-03-31',
        'last_communication_at': '2026-12-31T09:30:00Z',
        'counter': 24,
        'active': true,
        'device_bindings': [
          {'reference': 'POS-1', 'label': 'Front counter'},
        ],
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZatcaWorkspacePanel(canManage: true, repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('zatca-retry-invoice-1')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('INV-1'), findsOneWidget);
    expect(find.text('Central invoicing service'), findsOneWidget);
    expect(find.byKey(const Key('zatca-retry-invoice-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('zatca-retry-invoice-1')));
    await tester.pumpAndSettle();
    expect(repository.retryCount, 1);

    await tester.tap(find.byKey(const Key('zatca-xml-invoice-1')));
    await tester.pumpAndSettle();
    expect(find.text('<Invoice>archived</Invoice>'), findsOneWidget);
  });

  testWidgets('developer onboarding submits OTP through the server workflow', (
    tester,
  ) async {
    final repository = _WorkspaceRepository(unit: null);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZatcaWorkspacePanel(canManage: true, repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('zatca-onboard')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('zatca-serial')),
      '1-coffee|2-model|3-sandbox',
    );
    await tester.tap(find.byKey(const Key('zatca-unit-save')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('zatca-otp-field')), '123345');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('zatca-otp-submit')));
    await tester.pumpAndSettle();
    expect(repository.registeredEnvironment, 'developer');
    expect(repository.onboardedEnvironment, 'sandbox');
    expect(repository.submittedOtp, '123345');
  });

  testWidgets(
    'subscription policy draft requires adviser reference and retries a pending event',
    (tester) async {
      final repository = _WorkspaceRepository(unit: null)
        ..includeSubscriptionWorkspace = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ZatcaWorkspacePanel(
              canManage: true,
              canApprovePolicies: true,
              repository: repository,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final addPolicy = find.byKey(const Key('zatca-subscription-add-policy'));
      await tester.scrollUntilVisible(
        addPolicy,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(addPolicy);
      await tester.pumpAndSettle();
      await tester.tap(addPolicy);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '15');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.subscriptionPolicySaveCount, 1);
      expect(repository.savedSubscriptionPolicy?['approval_status'], 'draft');

      final approve = find.byKey(
        const Key('zatca-subscription-approve-policy-1'),
      );
      await tester.scrollUntilVisible(
        approve,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(approve);
      await tester.pumpAndSettle();
      await tester.tap(approve);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Synthetic adviser review',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.subscriptionPolicyApproveCount, 1);
      expect(repository.approvedPolicyId, 'policy-1');
      expect(repository.advisorReference, 'Synthetic adviser review');

      final retry = find.byKey(const Key('zatca-subscription-retry-event-1'));
      await tester.scrollUntilVisible(
        retry,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(repository.subscriptionEventRetryCount, 1);
    },
  );
}
