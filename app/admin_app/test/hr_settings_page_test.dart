import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/hr/settings/hr_settings_cubit.dart';
import 'package:admin_app/features/hr/settings/hr_settings_page.dart';
import 'package:admin_app/features/hr/settings/hr_settings_repository.dart';

class _FakeHrSettingsRepository implements HrSettingsRepository {
  var loads = 0;
  var policyLoads = 0;
  var saves = 0;
  var prorationDrafts = 0;
  var approvedPolicyId = '';
  var requestedBy = 'staff-1';
  List<HrPayrollProrationPolicy> policies = const [];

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
      MaterialApp(
        home: Scaffold(body: HrSettingsPage(canManage: true, cubit: cubit)),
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
    expect(find.text(S.hrPolicyDraftSaved), findsOneWidget);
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
}
