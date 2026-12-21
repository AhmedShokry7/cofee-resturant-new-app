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

abstract interface class HrSettingsRepository {
  Future<Map<String, dynamic>> load();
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
    return map['settings'] is Map
        ? Map<String, dynamic>.from(map['settings'] as Map)
        : <String, dynamic>{};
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
