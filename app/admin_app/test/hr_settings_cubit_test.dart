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
  String? savedWorkHourBasis;
  String? savedWorkHourReference;
  DateTime? savedWorkHourEffectiveOn;
  String? savedArticle99StaffId;
  int? savedArticle99Limit;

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
  Future<void> saveScheduleWorkHourPolicy({
    required String basis,
    required String sourceReference,
    required DateTime effectiveOn,
  }) async {
    savedWorkHourBasis = basis;
    savedWorkHourReference = sourceReference;
    savedWorkHourEffectiveOn = effectiveOn;
    values = {
      ...values,
      'standard_work_hour_basis': basis,
      'standard_work_hour_reference': sourceReference,
      'standard_work_hour_effective_on': effectiveOn.toIso8601String(),
    };
  }

  @override
  Future<void> saveArticle99EmployeeWorkHourPolicy({
    required String staffId,
    required int dailyWorkLimitMinutes,
    required String jobTitle,
    required String establishmentActivity,
    required String sourceReference,
    required DateTime effectiveFrom,
  }) async {
    savedArticle99StaffId = staffId;
    savedArticle99Limit = dailyWorkLimitMinutes;
    values = {
      ...values,
      'article99_employee_work_hour_policies': [
        {
          'staff_id': staffId,
          'daily_work_limit_minutes': dailyWorkLimitMinutes,
        },
      ],
    };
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
    'saves the establishment work-hour basis as an audited policy',
    () async {
      final repository = _SettingsRepository();
      final cubit = HrSettingsCubit(repository: repository);
      final effectiveOn = DateTime(2027, 2, 1);
      final saved = await cubit.saveScheduleWorkHourPolicy(
        basis: 'weekly',
        sourceReference: 'HR-WORK-HOURS-2027',
        effectiveOn: effectiveOn,
      );

      expect(saved, isTrue);
      expect(repository.savedWorkHourBasis, 'weekly');
      expect(repository.savedWorkHourReference, 'HR-WORK-HOURS-2027');
      expect(repository.savedWorkHourEffectiveOn, effectiveOn);
      expect(cubit.state.values['standard_work_hour_basis'], 'weekly');
      await cubit.close();
    },
  );

  test('saves an audited employee-specific Article 99 daily limit', () async {
    final repository = _SettingsRepository();
    final cubit = HrSettingsCubit(repository: repository);
    final saved = await cubit.saveArticle99EmployeeWorkHourPolicy(
      staffId: 'worker-1',
      dailyWorkLimitMinutes: 540,
      jobTitle: 'Barista',
      establishmentActivity: 'Cafe',
      sourceReference: 'NCAR 1/836 and license review HR-42',
      effectiveFrom: DateTime(2027, 1, 1),
    );

    expect(saved, isTrue);
    expect(repository.savedArticle99StaffId, 'worker-1');
    expect(repository.savedArticle99Limit, 540);
    await cubit.close();
  });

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
