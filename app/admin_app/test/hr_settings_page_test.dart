import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/hr/settings/hr_settings_cubit.dart';
import 'package:admin_app/features/hr/settings/hr_leave_policy_strings.dart';
import 'package:admin_app/features/hr/settings/hr_settings_page.dart';
import 'package:admin_app/features/hr/settings/hr_settings_repository.dart';

import 'hr_compact_layout_support.dart';

class _FakeHrSettingsRepository implements HrSettingsRepository {
  var loads = 0;
  var policyLoads = 0;
  var saves = 0;
  var prorationDrafts = 0;
  var approvedPolicyId = '';
  var approvedLeavePolicyId = '';
  var leaveDrafts = 0;
  var requestedBy = 'staff-1';
  List<HrPayrollProrationPolicy> policies = const [];
  List<Map<String, dynamic>> leaveTypes = const [];
  List<HrLeavePolicyVersion> leavePolicies = const [];
  String? savedLeaveTypeId;
  String? appliedLeaveTypeId;
  int appliedLeaveCount = 0;
  var settlementDrafts = 0;
  var approvedSettlementPolicyId = '';
  List<HrSettlementPolicyVersion> settlementPolicies = const [];

  @override
  Future<HrPayrollProrationHistory> loadProrationPolicies() async {
    policyLoads++;
    return HrPayrollProrationHistory(
      requestedBy: requestedBy,
      policies: policies,
    );
  }

  @override
  Future<void> saveProrationDraft({
    String? policyId,
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required String method,
    required String sourceReference,
    String? note,
  }) async {
    prorationDrafts++;
  }

  @override
  Future<void> approveProrationPolicy(String policyId) async {
    approvedPolicyId = policyId;
  }

  @override
  Future<HrLeavePolicyHistory> loadLeavePolicies() async =>
      HrLeavePolicyHistory(
        leaveTypes: leaveTypes,
        policies: leavePolicies,
        requestedBy: requestedBy,
      );

  @override
  Future<void> saveLeavePolicyDraft({
    required String leaveTypeId,
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required double annualEntitlementDays,
    required String accrualMethod,
    required double carryoverCapDays,
    required String dayCountBasis,
    required String sourceReference,
    String? note,
  }) async {
    leaveDrafts++;
    savedLeaveTypeId = leaveTypeId;
  }

  @override
  Future<void> approveLeavePolicy(String policyId) async {
    approvedLeavePolicyId = policyId;
  }

  @override
  Future<Map<String, dynamic>> applyLeaveAccrual({
    required String leaveTypeId,
    required int year,
  }) async {
    appliedLeaveTypeId = leaveTypeId;
    return <String, dynamic>{
      'leave_type_id': leaveTypeId,
      'year': year,
      'applied_count': ++appliedLeaveCount,
      'skipped_existing_balance_count': 0,
    };
  }

  @override
  Future<HrSettlementPolicyHistory> loadSettlementPolicies() async =>
      HrSettlementPolicyHistory(
        policies: settlementPolicies,
        requestedBy: requestedBy,
      );

  @override
  Future<void> saveSettlementPolicyDraft({
    String? policyId,
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required String currencyCode,
    required String ruleDescription,
    required String sourceReference,
  }) async {
    settlementDrafts++;
  }

  @override
  Future<void> approveSettlementPolicy(String policyId) async {
    approvedSettlementPolicyId = policyId;
  }

  @override
  Future<Map<String, dynamic>> load() async {
    loads++;
    return const {};
  }

  @override
  Future<void> save({
    required String timeZone,
    required int graceMinutes,
    double? lateRate,
    double? earlyRate,
    double? absenceRate,
    required bool cashierDeductions,
    double? deductionCap,
    double? unpaidLeaveRate,
  }) async {
    saves++;
  }
}

void main() {
  testWidgets('HR settings denies access without manage permission', (
    tester,
  ) async {
    final repository = _FakeHrSettingsRepository();
    final cubit = HrSettingsCubit(repository: repository);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrSettingsPage(canManage: false, cubit: cubit)),
      ),
    );
    await tester.pump();

    expect(repository.loads, 0);
    expect(repository.saves, 0);
    expect(find.text(S.errorNoPermission), findsOneWidget);
    expect(find.text(S.hrSettingsSave), findsNothing);
  });

  testWidgets('saves a sourced payroll proration draft from HR settings', (
    tester,
  ) async {
    final repository = _FakeHrSettingsRepository();
    final cubit = HrSettingsCubit(repository: repository);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(body: HrSettingsPage(canManage: true, cubit: cubit)),
        ),
      ),
    );
    await cubit.load();
    await tester.pumpAndSettle();

    expect(find.text(S.hrProrationPolicy), findsOneWidget);
    expect(find.text(S.hrPolicySaveDraft), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('hrProrationSource')));
    await tester.enterText(
      find.byKey(const ValueKey('hrProrationSource')),
      'HR-POLICY-2027-01',
    );
    await tester.ensureVisible(find.text(S.hrPolicySaveDraft));
    await tester.tap(find.text(S.hrPolicySaveDraft));
    await tester.pumpAndSettle();

    expect(repository.prorationDrafts, 1);
    expect(repository.policyLoads, greaterThanOrEqualTo(2));
    expect(cubit.state.prorationError, isNull);
  });

  testWidgets('policy preparer cannot approve their own draft in the UI', (
    tester,
  ) async {
    final repository = _FakeHrSettingsRepository()
      ..policies = [
        HrPayrollProrationPolicy(
          id: 'policy-1',
          version: 1,
          effectiveFrom: DateTime(2027, 1),
          effectiveTo: null,
          method: 'calendar_days',
          sourceReference: 'HR-POLICY-2027-01',
          note: null,
          status: 'draft',
          preparedBy: 'staff-1',
          preparedAt: null,
          approvedBy: null,
          approvedAt: null,
        ),
      ];
    final cubit = HrSettingsCubit(repository: repository);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrSettingsPage(canManage: true, cubit: cubit)),
      ),
    );
    await cubit.load();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(S.hrPolicyMakerCannotApprove));

    expect(find.text(S.hrPolicyMakerCannotApprove), findsOneWidget);
    expect(find.text(S.hrPolicyApprove), findsNothing);
    expect(repository.approvedPolicyId, isEmpty);
  });

  testWidgets('shows readable payroll policy preparer and approver names', (
    tester,
  ) async {
    final repository = _FakeHrSettingsRepository()
      ..policies = [
        HrPayrollProrationPolicy(
          id: 'policy-approved',
          version: 1,
          effectiveFrom: DateTime(2027, 1),
          effectiveTo: null,
          method: 'calendar_days',
          sourceReference: 'HR-POLICY-2027-01',
          note: null,
          status: 'approved',
          preparedBy: 'staff-1',
          preparedByName: 'Prepared Manager',
          preparedAt: null,
          approvedBy: 'staff-2',
          approvedByName: 'Approving Manager',
          approvedAt: DateTime(2026, 12),
        ),
      ];
    final cubit = HrSettingsCubit(repository: repository);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrSettingsPage(canManage: true, cubit: cubit)),
      ),
    );
    await cubit.load();
    await tester.pumpAndSettle();

    expect(
      find.text('${S.hrPolicyPreparedBy}: Prepared Manager'),
      findsOneWidget,
    );
    expect(
      find.text('${S.hrPolicyApprovedBy}: Approving Manager'),
      findsOneWidget,
    );
    expect(find.text('${S.hrPolicyPreparedBy}: staff-1'), findsNothing);
    expect(find.text('${S.hrPolicyApprovedBy}: staff-2'), findsNothing);
  });

  testWidgets('saves an explicitly sourced leave policy draft', (tester) async {
    final repository = _FakeHrSettingsRepository()
      ..leaveTypes = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'leave-annual',
          'code': 'annual',
          'name_en': 'Annual leave',
          'name_ar': 'إجازة سنوية',
          'tracks_balance': true,
        },
      ];
    final cubit = HrSettingsCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(body: HrSettingsPage(canManage: true, cubit: cubit)),
        ),
      ),
    );
    await cubit.load();
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('hrLeaveAnnualEntitlement')),
      '24',
    );
    await tester.enterText(
      find.byKey(const ValueKey('hrLeaveCarryoverCap')),
      '5',
    );
    await tester.enterText(
      find.byKey(const ValueKey('hrLeavePolicySource')),
      'Company Leave Policy 2027, section 4',
    );
    final accrualMethod = find.byKey(const ValueKey('hrLeaveAccrualMethod'));
    await tester.ensureVisible(accrualMethod);
    await tester.pumpAndSettle();
    await tester.tap(accrualMethod);
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrLeavePolicyStrings.serviceDayProrated).last);
    await tester.pumpAndSettle();
    final dayCountBasis = find.byKey(const ValueKey('hrLeaveDayCountBasis'));
    await tester.ensureVisible(dayCountBasis);
    await tester.pumpAndSettle();
    await tester.tap(dayCountBasis);
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrLeavePolicyStrings.publishedWorkdays).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('hrLeavePolicySaveDraft')),
    );
    await tester.tap(find.byKey(const ValueKey('hrLeavePolicySaveDraft')));
    await tester.pumpAndSettle();

    expect(repository.leaveDrafts, 1);
    expect(repository.savedLeaveTypeId, 'leave-annual');
    expect(cubit.state.leavePolicyError, isNull);
  });

  testWidgets('leave policy preparer cannot approve their own draft', (
    tester,
  ) async {
    final repository = _FakeHrSettingsRepository()
      ..leaveTypes = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'leave-annual',
          'name_en': 'Annual leave',
          'tracks_balance': true,
        },
      ]
      ..leavePolicies = <HrLeavePolicyVersion>[
        HrLeavePolicyVersion(
          id: 'leave-policy-1',
          leaveTypeId: 'leave-annual',
          leaveTypeNameAr: 'إجازة سنوية',
          leaveTypeNameEn: 'Annual leave',
          version: 1,
          effectiveFrom: DateTime(DateTime.now().year),
          effectiveTo: null,
          annualEntitlementDays: 24,
          accrualMethod: 'annual_upfront',
          carryoverCapDays: 0,
          dayCountBasis: 'calendar_days',
          sourceReference: 'Company policy A-4',
          note: '',
          status: 'draft',
          preparedBy: 'staff-1',
          preparedByName: 'Maker',
          approvedBy: null,
          approvedByName: null,
        ),
      ];
    final cubit = HrSettingsCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrSettingsPage(canManage: true, cubit: cubit)),
      ),
    );
    await cubit.load();
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.text(HrLeavePolicyStrings.makerCannotApprove),
    );

    expect(find.text(HrLeavePolicyStrings.makerCannotApprove), findsOneWidget);
    expect(find.text(HrLeavePolicyStrings.approve), findsNothing);
    expect(repository.approvedLeavePolicyId, isEmpty);
  });

  testWidgets('applies only an approved full-year leave accrual policy', (
    tester,
  ) async {
    final repository = _FakeHrSettingsRepository()
      ..leaveTypes = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'leave-annual',
          'name_en': 'Annual leave',
          'tracks_balance': true,
        },
      ]
      ..leavePolicies = <HrLeavePolicyVersion>[
        HrLeavePolicyVersion(
          id: 'leave-policy-approved',
          leaveTypeId: 'leave-annual',
          leaveTypeNameAr: 'إجازة سنوية',
          leaveTypeNameEn: 'Annual leave',
          version: 1,
          effectiveFrom: DateTime(DateTime.now().year),
          effectiveTo: null,
          annualEntitlementDays: 24,
          accrualMethod: 'annual_upfront',
          carryoverCapDays: 0,
          dayCountBasis: 'calendar_days',
          sourceReference: 'Company policy A-4',
          note: '',
          status: 'approved',
          preparedBy: 'staff-2',
          preparedByName: 'Maker',
          approvedBy: 'staff-3',
          approvedByName: 'Checker',
        ),
      ];
    final cubit = HrSettingsCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrSettingsPage(canManage: true, cubit: cubit)),
      ),
    );
    await cubit.load();
    await tester.pumpAndSettle();
    final apply = find.byKey(
      const ValueKey('applyLeavePolicy-leave-policy-approved'),
    );
    expect(
      find.byKey(const ValueKey('hrLeavePolicy-leave-policy-approved')),
      findsOneWidget,
    );
    expect(apply, findsOneWidget);
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirmLeaveAccrual')));
    await tester.pumpAndSettle();

    expect(repository.appliedLeaveCount, 1);
    expect(repository.appliedLeaveTypeId, 'leave-annual');
    expect(cubit.state.leaveAccrualResult?['year'], DateTime.now().year);
  });

  testWidgets('saves a sourced versioned settlement rule without a formula', (
    tester,
  ) async {
    final repository = _FakeHrSettingsRepository();
    final cubit = HrSettingsCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(body: HrSettingsPage(canManage: true, cubit: cubit)),
        ),
      ),
    );
    await cubit.load();
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('hrSettlementPolicyCurrency')),
      'USD',
    );
    await tester.enterText(
      find.byKey(const ValueKey('hrSettlementPolicyRule')),
      'Prepare manually from the company offboarding policy.',
    );
    await tester.enterText(
      find.byKey(const ValueKey('hrSettlementPolicySource')),
      'Company policy EOS-2026 section 7',
    );
    final save = find.byKey(const ValueKey('hrSettlementPolicySaveDraft'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(repository.settlementDrafts, 1);
  });

  testWidgets('settings page fits compact RTL with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrSettingsCubit(repository: _FakeHrSettingsRepository());
    await cubit.load();
    await tester.pumpWidget(
      ToastificationWrapper(
        child: hrCompactRtlTestApp(
          HrSettingsPage(canManage: true, cubit: cubit),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(S.hrSettings), findsOneWidget);
    await cubit.close();
  });
}
