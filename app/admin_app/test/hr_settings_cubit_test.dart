import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/hr/settings/hr_settings_cubit.dart';
import 'package:admin_app/features/hr/settings/hr_settings_repository.dart';

class _SettingsRepository implements HrSettingsRepository {
  Map<String, dynamic> values = {
    'business_time_zone': 'Asia/Riyadh',
    'late_grace_minutes': 5,
    'late_minute_rate': null,
    'cashier_deduction_allowed': false,
  };
  double? savedLateRate;
  int? savedGrace;
  var approvedPolicyId = '';
  DateTime? prorationStart;
  String? leaveTypeId;
  int? leaveYear;
  String? settlementCurrency;

  @override
  Future<HrPayrollProrationHistory> loadProrationPolicies() async =>
      const HrPayrollProrationHistory(requestedBy: 'manager-2', policies: []);

  @override
  Future<void> saveProrationDraft({
    String? policyId,
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required String method,
    required String sourceReference,
    String? note,
  }) async {
    prorationStart = effectiveFrom;
  }

  @override
  Future<void> approveProrationPolicy(String policyId) async {
    approvedPolicyId = policyId;
  }

  @override
  Future<HrLeavePolicyHistory> loadLeavePolicies() async =>
      const HrLeavePolicyHistory(
        leaveTypes: <Map<String, dynamic>>[],
        policies: <HrLeavePolicyVersion>[],
        requestedBy: 'manager-2',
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
    this.leaveTypeId = leaveTypeId;
  }

  @override
  Future<void> approveLeavePolicy(String policyId) async {
    approvedPolicyId = policyId;
  }

  @override
  Future<Map<String, dynamic>> applyLeaveAccrual({
    required String leaveTypeId,
    required int year,
  }) async {
    this.leaveTypeId = leaveTypeId;
    leaveYear = year;
    return <String, dynamic>{'leave_type_id': leaveTypeId, 'year': year};
  }

  @override
  Future<HrSettlementPolicyHistory> loadSettlementPolicies() async =>
      const HrSettlementPolicyHistory(
        policies: <HrSettlementPolicyVersion>[],
        requestedBy: 'manager-2',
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
    settlementCurrency = currencyCode;
  }

  @override
  Future<void> approveSettlementPolicy(String policyId) async {
    approvedPolicyId = policyId;
  }

  @override
  Future<Map<String, dynamic>> load() async => values;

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
    savedLateRate = lateRate;
    savedGrace = graceMinutes;
    values = {
      ...values,
      'business_time_zone': timeZone,
      'late_grace_minutes': graceMinutes,
      'cashier_deduction_allowed': cashierDeductions,
    };
  }
}

void main() {
  test(
    'loads current settings and keeps withheld policy fields nullable',
    () async {
      final repository = _SettingsRepository();
      final cubit = HrSettingsCubit(repository: repository);
      await cubit.load();

      expect(cubit.state.status, HrSettingsStatus.ready);
      expect(cubit.state.values['business_time_zone'], 'Asia/Riyadh');
      expect(cubit.state.values['late_minute_rate'], isNull);
      expect(cubit.state.prorationRequestedBy, 'manager-2');
      await cubit.close();
    },
  );

  test(
    'saves editable values while blank protected rates remain unchanged',
    () async {
      final repository = _SettingsRepository();
      final cubit = HrSettingsCubit(repository: repository);
      await cubit.load();
      final saved = await cubit.save(
        timeZone: 'Asia/Riyadh',
        graceMinutes: 10,
        cashierDeductions: false,
      );

      expect(saved, isTrue);
      expect(repository.savedGrace, 10);
      expect(repository.savedLateRate, isNull);
      expect(cubit.state.values['late_minute_rate'], isNull);
      await cubit.close();
    },
  );

  test(
    'saves and approves versioned proration policies through repository',
    () async {
      final repository = _SettingsRepository();
      final cubit = HrSettingsCubit(repository: repository);
      await cubit.load();
      final starts = DateTime(2027, 1);

      expect(
        await cubit.saveProrationDraft(
          effectiveFrom: starts,
          method: 'calendar_days',
          sourceReference: 'HR-POL-2027-01',
        ),
        isTrue,
      );
      expect(repository.prorationStart, starts);
      expect(await cubit.approveProrationPolicy('policy-1'), isTrue);
      expect(repository.approvedPolicyId, 'policy-1');
      expect(cubit.state.policySaving, isFalse);
      await cubit.close();
    },
  );
}
