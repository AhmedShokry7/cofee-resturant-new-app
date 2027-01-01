import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';

class HrPayrollProrationPolicy {
  const HrPayrollProrationPolicy({
    required this.id,
    required this.version,
    required this.effectiveFrom,
    required this.effectiveTo,
    required this.method,
    required this.sourceReference,
    required this.note,
    required this.status,
    required this.preparedBy,
    this.preparedByName,
    required this.preparedAt,
    required this.approvedBy,
    this.approvedByName,
    required this.approvedAt,
  });

  final String id;
  final int version;
  final DateTime effectiveFrom;
  final DateTime? effectiveTo;
  final String method;
  final String sourceReference;
  final String? note;
  final String status;
  final String? preparedBy;
  final String? preparedByName;
  final DateTime? preparedAt;
  final String? approvedBy;
  final String? approvedByName;
  final DateTime? approvedAt;

  factory HrPayrollProrationPolicy.fromJson(Map<String, dynamic> json) =>
      HrPayrollProrationPolicy(
        id: json['id']?.toString() ?? '',
        version: int.tryParse(json['version']?.toString() ?? '') ?? 0,
        effectiveFrom: DateTime.parse(json['effective_from'].toString()),
        effectiveTo: json['effective_to'] == null
            ? null
            : DateTime.parse(json['effective_to'].toString()),
        method: json['proration_method']?.toString() ?? '',
        sourceReference: json['source_reference']?.toString() ?? '',
        note: json['note']?.toString(),
        status: json['status']?.toString() ?? '',
        preparedBy: json['prepared_by']?.toString(),
        preparedByName: json['prepared_by_name']?.toString(),
        preparedAt: json['prepared_at'] == null
            ? null
            : DateTime.tryParse(json['prepared_at'].toString()),
        approvedBy: json['approved_by']?.toString(),
        approvedByName: json['approved_by_name']?.toString(),
        approvedAt: json['approved_at'] == null
            ? null
            : DateTime.tryParse(json['approved_at'].toString()),
      );
}

class HrPayrollProrationHistory {
  const HrPayrollProrationHistory({
    required this.requestedBy,
    required this.policies,
  });

  final String? requestedBy;
  final List<HrPayrollProrationPolicy> policies;
}

class HrLeavePolicyVersion {
  const HrLeavePolicyVersion({
    required this.id,
    required this.leaveTypeId,
    required this.leaveTypeNameAr,
    required this.leaveTypeNameEn,
    required this.version,
    required this.effectiveFrom,
    required this.effectiveTo,
    required this.annualEntitlementDays,
    required this.accrualMethod,
    required this.carryoverCapDays,
    required this.dayCountBasis,
    required this.sourceReference,
    required this.note,
    required this.status,
    required this.preparedBy,
    required this.preparedByName,
    required this.approvedBy,
    required this.approvedByName,
  });

  final String id;
  final String leaveTypeId;
  final String leaveTypeNameAr;
  final String leaveTypeNameEn;
  final int version;
  final DateTime effectiveFrom;
  final DateTime? effectiveTo;
  final double annualEntitlementDays;
  final String accrualMethod;
  final double carryoverCapDays;
  final String dayCountBasis;
  final String sourceReference;
  final String note;
  final String status;
  final String? preparedBy;
  final String? preparedByName;
  final String? approvedBy;
  final String? approvedByName;

  factory HrLeavePolicyVersion.fromJson(
    Map<String, dynamic> json,
  ) => HrLeavePolicyVersion(
    id: json['id']?.toString() ?? '',
    leaveTypeId: json['leave_type_id']?.toString() ?? '',
    leaveTypeNameAr: json['leave_type_name_ar']?.toString() ?? '',
    leaveTypeNameEn: json['leave_type_name_en']?.toString() ?? '',
    version: int.tryParse(json['version']?.toString() ?? '') ?? 0,
    effectiveFrom: DateTime.parse(json['effective_from'].toString()),
    effectiveTo: json['effective_to'] == null
        ? null
        : DateTime.parse(json['effective_to'].toString()),
    annualEntitlementDays:
        double.tryParse(json['annual_entitlement_days']?.toString() ?? '') ?? 0,
    accrualMethod: json['accrual_method']?.toString() ?? '',
    carryoverCapDays:
        double.tryParse(json['carryover_cap_days']?.toString() ?? '') ?? 0,
    dayCountBasis: json['day_count_basis']?.toString() ?? '',
    sourceReference: json['source_reference']?.toString() ?? '',
    note: json['note']?.toString() ?? '',
    status: json['status']?.toString() ?? '',
    preparedBy: json['prepared_by']?.toString(),
    preparedByName: json['prepared_by_name']?.toString(),
    approvedBy: json['approved_by']?.toString(),
    approvedByName: json['approved_by_name']?.toString(),
  );
}

class HrLeavePolicyHistory {
  const HrLeavePolicyHistory({
    required this.leaveTypes,
    required this.policies,
    required this.requestedBy,
  });

  final List<Map<String, dynamic>> leaveTypes;
  final List<HrLeavePolicyVersion> policies;
  final String? requestedBy;
}

class HrSettlementPolicyVersion {
  const HrSettlementPolicyVersion({
    required this.id,
    required this.version,
    required this.effectiveFrom,
    required this.effectiveTo,
    required this.currencyCode,
    required this.ruleDescription,
    required this.sourceReference,
    required this.status,
    required this.preparedBy,
    required this.preparedByName,
    required this.approvedBy,
    required this.approvedByName,
  });

  final String id;
  final int version;
  final DateTime effectiveFrom;
  final DateTime? effectiveTo;
  final String currencyCode;
  final String ruleDescription;
  final String sourceReference;
  final String status;
  final String? preparedBy;
  final String? preparedByName;
  final String? approvedBy;
  final String? approvedByName;

  factory HrSettlementPolicyVersion.fromJson(Map<String, dynamic> json) =>
      HrSettlementPolicyVersion(
        id: json['id']?.toString() ?? '',
        version: int.tryParse(json['version']?.toString() ?? '') ?? 0,
        effectiveFrom: DateTime.parse(json['effective_from'].toString()),
        effectiveTo: json['effective_to'] == null
            ? null
            : DateTime.parse(json['effective_to'].toString()),
        currencyCode: json['currency_code']?.toString() ?? '',
        ruleDescription: json['rule_description']?.toString() ?? '',
        sourceReference: json['source_reference']?.toString() ?? '',
        status: json['status']?.toString() ?? '',
        preparedBy: json['prepared_by']?.toString(),
        preparedByName: json['prepared_by_name']?.toString(),
        approvedBy: json['approved_by']?.toString(),
        approvedByName: json['approved_by_name']?.toString(),
      );
}

class HrSettlementPolicyHistory {
  const HrSettlementPolicyHistory({
    required this.policies,
    required this.requestedBy,
  });

  final List<HrSettlementPolicyVersion> policies;
  final String? requestedBy;
}

abstract interface class HrSettingsRepository {
  Future<Map<String, dynamic>> load();
  Future<void> saveScheduleWorkHourPolicy({
    required String basis,
    required String sourceReference,
    required DateTime effectiveOn,
  });
  Future<void> saveArticle99EmployeeWorkHourPolicy({
    required String staffId,
    required int dailyWorkLimitMinutes,
    required String jobTitle,
    required String establishmentActivity,
    required String sourceReference,
    required DateTime effectiveFrom,
  });
  Future<HrPayrollProrationHistory> loadProrationPolicies();
  Future<void> saveProrationDraft({
    String? policyId,
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required String method,
    required String sourceReference,
    String? note,
  });
  Future<void> approveProrationPolicy(String policyId);
  Future<HrLeavePolicyHistory> loadLeavePolicies();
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
  });
  Future<void> approveLeavePolicy(String policyId);
  Future<Map<String, dynamic>> applyLeaveAccrual({
    required String leaveTypeId,
    required int year,
  });
  Future<HrSettlementPolicyHistory> loadSettlementPolicies();
  Future<void> saveSettlementPolicyDraft({
    String? policyId,
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required String currencyCode,
    required String ruleDescription,
    required String sourceReference,
  });
  Future<void> approveSettlementPolicy(String policyId);
  Future<void> save({
    required String timeZone,
    required int graceMinutes,
    double? lateRate,
    double? earlyRate,
    double? absenceRate,
    required bool cashierDeductions,
    double? deductionCap,
    double? unpaidLeaveRate,
  });
}

class SupabaseHrSettingsRepository implements HrSettingsRepository {
  SupabaseHrSettingsRepository({this._client});
  final SupabaseClient? _client;
  SupabaseClient get client => _client ?? SupabaseService.client;

  @override
  Future<Map<String, dynamic>> load() async {
    final raw = await client.rpc('admin_hr_reference');
    final map = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final settings = map['settings'] is Map
        ? Map<String, dynamic>.from(map['settings'] as Map)
        : <String, dynamic>{};
    final schedulePolicy = await client.rpc(
      'admin_hr_schedule_work_hour_policy',
    );
    if (schedulePolicy is Map) {
      settings.addAll(Map<String, dynamic>.from(schedulePolicy));
    }
    try {
      final employees = await client.rpc(
        'admin_hr_employees',
        params: {
          'p_search': null,
          'p_branch_id': null,
          'p_status': null,
          'p_department': null,
        },
      );
      settings['article99_employees'] = employees is List
          ? employees.whereType<Map>().map(Map<String, dynamic>.from).toList()
          : const <Map<String, dynamic>>[];
    } on PostgrestException catch (error) {
      if (error.code != '42501' && error.code != '42883') rethrow;
      settings['article99_employees'] = const <Map<String, dynamic>>[];
    }
    try {
      final article99 = await client.rpc(
        'admin_hr_article99_employee_work_hour_policies',
      );
      settings['article99_employee_work_hour_policies'] = article99 is List
          ? article99.whereType<Map>().map(Map<String, dynamic>.from).toList()
          : const <Map<String, dynamic>>[];
    } on PostgrestException catch (error) {
      if (error.code != '42501' && error.code != '42883') rethrow;
      settings['article99_employee_work_hour_policies'] =
          const <Map<String, dynamic>>[];
    }
    return settings;
  }

  @override
  Future<void> saveScheduleWorkHourPolicy({
    required String basis,
    required String sourceReference,
    required DateTime effectiveOn,
  }) async {
    await client.rpc(
      'admin_hr_save_schedule_work_hour_policy',
      params: {
        'p_basis': basis,
        'p_source_reference': sourceReference.trim(),
        'p_effective_on': _isoDate(effectiveOn),
      },
    );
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
    await client.rpc(
      'admin_hr_save_article99_employee_work_hour_policy',
      params: {
        'p_staff_id': staffId,
        'p_daily_work_limit_minutes': dailyWorkLimitMinutes,
        'p_job_title': jobTitle.trim(),
        'p_establishment_activity': establishmentActivity.trim(),
        'p_source_reference': sourceReference.trim(),
        'p_effective_from': _isoDate(effectiveFrom),
        'p_establishment_activity_verified': true,
        'p_employee_job_verified': true,
      },
    );
  }

  @override
  Future<HrPayrollProrationHistory> loadProrationPolicies() async {
    final raw = await client.rpc('admin_hr_payroll_proration_policies');
    final map = raw is Map ? Map<String, dynamic>.from(raw) : const {};
    final rows = map['policies'] is List ? map['policies'] as List : const [];
    return HrPayrollProrationHistory(
      requestedBy: map['requested_by']?.toString(),
      policies: rows
          .whereType<Map>()
          .map(
            (row) => HrPayrollProrationPolicy.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList(growable: false),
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
    await client.rpc(
      'admin_hr_save_payroll_proration_draft',
      params: {
        'p_policy_id': policyId,
        'p_effective_from': _isoDate(effectiveFrom),
        'p_effective_to': effectiveTo == null ? null : _isoDate(effectiveTo),
        'p_proration_method': method,
        'p_source_reference': sourceReference.trim(),
        'p_note': note?.trim(),
      },
    );
  }

  @override
  Future<void> approveProrationPolicy(String policyId) async {
    await client.rpc(
      'admin_hr_approve_payroll_proration_policy',
      params: {'p_policy_id': policyId},
    );
  }

  @override
  Future<HrLeavePolicyHistory> loadLeavePolicies() async {
    final raw = await client.rpc('admin_hr_leave_policy_history');
    if (raw is! Map) {
      throw const FormatException('Invalid leave policy history');
    }
    final types = raw['leave_types'] is List
        ? raw['leave_types'] as List
        : const [];
    final rows = raw['policies'] is List ? raw['policies'] as List : const [];
    return HrLeavePolicyHistory(
      leaveTypes: types
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList(growable: false),
      policies: rows
          .whereType<Map>()
          .map(
            (row) =>
                HrLeavePolicyVersion.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false),
      requestedBy: raw['requested_by']?.toString(),
    );
  }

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
    await client.rpc(
      'admin_hr_save_leave_policy_draft',
      params: {
        'p_leave_type_id': leaveTypeId,
        'p_effective_from': _isoDate(effectiveFrom),
        'p_effective_to': effectiveTo == null ? null : _isoDate(effectiveTo),
        'p_annual_entitlement_days': annualEntitlementDays,
        'p_accrual_method': accrualMethod,
        'p_carryover_cap_days': carryoverCapDays,
        'p_day_count_basis': dayCountBasis,
        'p_source_reference': sourceReference.trim(),
        'p_note': note?.trim(),
      },
    );
  }

  @override
  Future<void> approveLeavePolicy(String policyId) async {
    await client.rpc(
      'admin_hr_approve_leave_policy',
      params: {'p_policy_id': policyId},
    );
  }

  @override
  Future<Map<String, dynamic>> applyLeaveAccrual({
    required String leaveTypeId,
    required int year,
  }) async {
    final raw = await client.rpc(
      'admin_hr_apply_leave_accrual',
      params: {'p_leave_type_id': leaveTypeId, 'p_year': year},
    );
    if (raw is! Map) {
      throw const FormatException('Invalid leave accrual result');
    }
    return Map<String, dynamic>.from(raw);
  }

  @override
  Future<HrSettlementPolicyHistory> loadSettlementPolicies() async {
    final raw = await client.rpc('admin_hr_settlement_policy_history');
    if (raw is! Map) {
      throw const FormatException('Invalid settlement policy history');
    }
    final rows = raw['policies'] is List ? raw['policies'] as List : const [];
    return HrSettlementPolicyHistory(
      requestedBy: raw['requested_by']?.toString(),
      policies: rows
          .whereType<Map>()
          .map(
            (row) => HrSettlementPolicyVersion.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<void> saveSettlementPolicyDraft({
    String? policyId,
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required String currencyCode,
    required String ruleDescription,
    required String sourceReference,
  }) async {
    await client.rpc(
      'admin_hr_save_settlement_policy_draft',
      params: {
        'p_policy_id': policyId,
        'p_effective_from': _isoDate(effectiveFrom),
        'p_effective_to': effectiveTo == null ? null : _isoDate(effectiveTo),
        'p_currency_code': currencyCode.trim().toUpperCase(),
        'p_rule_description': ruleDescription.trim(),
        'p_source_reference': sourceReference.trim(),
      },
    );
  }

  @override
  Future<void> approveSettlementPolicy(String policyId) async {
    await client.rpc(
      'admin_hr_approve_settlement_policy',
      params: {'p_policy_id': policyId},
    );
  }

  String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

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
    await client.rpc(
      'admin_hr_update_settings',
      params: {
        'p_business_time_zone': timeZone.trim(),
        'p_late_grace_minutes': graceMinutes,
        'p_late_minute_rate': lateRate,
        'p_early_minute_rate': earlyRate,
        'p_absence_day_rate': absenceRate,
        'p_cashier_deduction_allowed': cashierDeductions,
        'p_max_salary_deduction_percent': deductionCap,
        'p_unpaid_leave_day_rate': unpaidLeaveRate,
      },
    );
  }
}
