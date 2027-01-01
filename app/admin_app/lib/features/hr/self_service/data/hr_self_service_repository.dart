import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/services/supabase_service.dart';
import 'hr_business_time.dart';

abstract interface class HrSelfServiceRepository {
  Future<Map<String, dynamic>> loadReference();

  Future<Map<String, dynamic>> loadAttendance();

  Future<List<Map<String, dynamic>>> loadSchedules(String staffId);

  Future<List<Map<String, dynamic>>> loadLeaveRequests(String staffId);

  Future<List<Map<String, dynamic>>> loadRequestHistory();

  Future<Map<String, dynamic>> loadMyOvertimeConsent();

  Future<List<Map<String, dynamic>>> loadMyOvertimeAssignments();

  Future<void> acknowledgeOvertimeAssignment(String assignmentId);

  Future<void> acceptOvertimeAbove720();

  Future<void> revokeOvertimeAbove720Consent();

  Future<List<Map<String, dynamic>>> loadMyDamageDeductions();

  Future<void> acknowledgeArticle91Notice(String discrepancyId);

  Future<void> appealDamageDeduction(String adjustmentId, String reason);

  Future<void> withdrawDamageAppeal(String appealId, String reason);

  Future<List<Map<String, dynamic>>> loadMyAttendanceBranches();

  Future<void> requestLeave({
    required String leaveTypeId,
    required DateTime startsOn,
    required DateTime endsOn,
    required String reason,
  });

  Future<void> requestAttendanceCorrection({
    required String staffId,
    required String? sessionId,
    required DateTime? clockInLocal,
    required DateTime? clockOutLocal,
    required String businessTimeZone,
    required String? branchId,
    required String reason,
  });

  Future<void> cancelLeaveRequest(String requestId);

  Future<void> clockIn(String branchId);

  Future<void> clockOut();

  Future<void> startBreak();

  Future<void> endBreak({required bool workerFree});
}

class SupabaseHrSelfServiceRepository implements HrSelfServiceRepository {
  SupabaseHrSelfServiceRepository({this._client});

  final SupabaseClient? _client;
  SupabaseClient get client => _client ?? SupabaseService.client;

  @override
  Future<Map<String, dynamic>> loadReference() async {
    final result = await client.rpc('admin_hr_reference');
    return result is Map ? Map<String, dynamic>.from(result) : const {};
  }

  @override
  Future<Map<String, dynamic>> loadAttendance() async {
    final result = await client.rpc(
      'hr_my_attendance',
      params: <String, dynamic>{'p_from': null, 'p_to': null},
    );
    return result is Map ? Map<String, dynamic>.from(result) : const {};
  }

  @override
  Future<List<Map<String, dynamic>>> loadSchedules(String staffId) async {
    final today = DateTime.now();
    final from = DateTime(today.year, today.month, today.day);
    final to = from.add(const Duration(days: 30));
    final result = await client.rpc(
      'admin_hr_schedules',
      params: {
        'p_from': _day(from),
        'p_to': _day(to),
        'p_branch_id': null,
        'p_staff_id': staffId,
      },
    );
    return _rows(result)
        .where((row) => row['status'] == 'published')
        .toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> loadLeaveRequests(String staffId) async {
    final result = await client.rpc(
      'admin_hr_leave_requests',
      params: {'p_status': null, 'p_staff_id': staffId},
    );
    return _rows(result);
  }

  @override
  Future<List<Map<String, dynamic>>> loadRequestHistory() async {
    final result = await client.rpc('hr_my_requests');
    return _rows(result);
  }

  @override
  Future<Map<String, dynamic>> loadMyOvertimeConsent() async {
    final result = await client.rpc(
      'hr_my_overtime_consent',
      params: {'p_year': null},
    );
    return result is Map ? Map<String, dynamic>.from(result) : const {};
  }

  @override
  Future<List<Map<String, dynamic>>> loadMyOvertimeAssignments() async =>
      _rows(await client.rpc('hr_my_overtime_assignments'));

  @override
  Future<void> acknowledgeOvertimeAssignment(String assignmentId) async {
    await client.rpc(
      'hr_acknowledge_overtime_assignment',
      params: {'p_assignment_id': assignmentId},
    );
  }

  @override
  Future<void> acceptOvertimeAbove720() async {
    await client.rpc('hr_accept_overtime_above_720', params: {'p_year': null});
  }

  @override
  Future<void> revokeOvertimeAbove720Consent() async {
    await client.rpc(
      'hr_revoke_overtime_above_720_consent',
      params: {'p_year': null},
    );
  }

  @override
  Future<List<Map<String, dynamic>>> loadMyDamageDeductions() async {
    final deductions = _rows(await client.rpc('hr_my_damage_deductions'));
    final courtRefunds = _rows(await client.rpc('hr_my_damage_court_refunds'));
    final notices = _rows(await client.rpc('hr_my_article91_notices'));
    final byAdjustment = {
      for (final row in courtRefunds) '${row['adjustment_id'] ?? ''}': row,
    };
    final byDiscrepancy = {
      for (final row in notices) '${row['discrepancy_id'] ?? ''}': row,
    };
    return deductions
        .map((deduction) {
          final court = byAdjustment['${deduction['adjustment_id'] ?? ''}'];
          final notice = byDiscrepancy['${deduction['source_id'] ?? ''}'];
          if (court == null && notice == null) return deduction;
          return {
            ...deduction,
            if (court != null) ...{
              'court_judgment_date': court['judgment_date'],
              'court_award_amount': court['employer_award_amount'],
              'court_amount_withheld': court['amount_withheld'],
              'court_refund_due': court['refund_due_amount'],
              'court_refund_paid': court['refund_paid_amount'],
              'court_refund_deadline': court['refund_deadline'],
              'court_refund_overdue': court['refund_overdue'],
            },
            if (notice != null) ...{
              'article91_notice_id': notice['discrepancy_id'],
              'notice_branch_name_ar': notice['branch_name_ar'],
              'notice_branch_name_en': notice['branch_name_en'],
              'notice_liability_basis': notice['liability_basis'],
              'notice_liability_evidence': notice['liability_evidence'],
              'notice_delivery_method': notice['delivery_method'],
              'notice_acknowledged_at': notice['acknowledged_at'],
            },
          };
        })
        .toList(growable: false);
  }

  @override
  Future<void> acknowledgeArticle91Notice(String discrepancyId) async {
    await client.rpc(
      'hr_acknowledge_my_article91_notice',
      params: {'p_discrepancy_id': discrepancyId},
    );
  }

  @override
  Future<void> appealDamageDeduction(String adjustmentId, String reason) async {
    await client.rpc(
      'hr_appeal_my_damage_deduction',
      params: {'p_adjustment_id': adjustmentId, 'p_reason': reason.trim()},
    );
  }

  @override
  Future<void> withdrawDamageAppeal(String appealId, String reason) async {
    await client.rpc(
      'hr_withdraw_my_damage_appeal',
      params: {'p_appeal_id': appealId, 'p_reason': reason.trim()},
    );
  }

  @override
  Future<List<Map<String, dynamic>>> loadMyAttendanceBranches() async {
    final result = await client.rpc('hr_my_attendance_branches');
    return _rows(result);
  }

  @override
  Future<void> requestLeave({
    required String leaveTypeId,
    required DateTime startsOn,
    required DateTime endsOn,
    required String reason,
  }) async {
    await client.rpc(
      'hr_request_leave',
      params: {
        'p_leave_type_id': leaveTypeId,
        'p_starts_on': _day(startsOn),
        'p_ends_on': _day(endsOn),
        'p_reason': reason.trim().isEmpty ? null : reason.trim(),
        'p_supporting_document': null,
      },
    );
  }

  @override
  Future<void> cancelLeaveRequest(String requestId) async {
    await client.rpc(
      'hr_cancel_leave_request',
      params: {'p_request_id': requestId, 'p_note': null},
    );
  }

  @override
  Future<void> requestAttendanceCorrection({
    required String staffId,
    required String? sessionId,
    required DateTime? clockInLocal,
    required DateTime? clockOutLocal,
    required String businessTimeZone,
    required String? branchId,
    required String reason,
  }) async {
    if (sessionId == null) {
      if (branchId == null || branchId.trim().isEmpty) {
        throw ArgumentError.value(
          branchId,
          'branchId',
          'Required for a missing attendance record.',
        );
      }
      await client.rpc(
        'hr_request_missing_attendance',
        params: {
          'p_branch_id': branchId,
          'p_clock_in': clockInLocal == null
              ? null
              : businessWallTimeInput(clockInLocal, businessTimeZone),
          'p_clock_out': clockOutLocal == null
              ? null
              : businessWallTimeInput(clockOutLocal, businessTimeZone),
          'p_reason': reason.trim(),
        },
      );
      return;
    }
    await client.rpc(
      'admin_hr_request_attendance_correction',
      params: {
        'p_staff_id': staffId,
        'p_session_id': sessionId,
        'p_clock_in': clockInLocal == null
            ? null
            : businessWallTimeInput(clockInLocal, businessTimeZone),
        'p_clock_out': clockOutLocal == null
            ? null
            : businessWallTimeInput(clockOutLocal, businessTimeZone),
        'p_reason': reason.trim(),
      },
    );
  }

  @override
  Future<void> clockIn(String branchId) async {
    await client.rpc(
      'hr_clock_in',
      params: <String, dynamic>{'p_branch_id': branchId, 'p_note': null},
    );
  }

  @override
  Future<void> clockOut() async {
    await client.rpc('hr_clock_out', params: <String, dynamic>{'p_note': null});
  }

  @override
  Future<void> startBreak() async {
    await client.rpc('hr_break_start');
  }

  @override
  Future<void> endBreak({required bool workerFree}) async {
    await client.rpc(
      'hr_break_end',
      params: <String, dynamic>{'p_worker_free': workerFree},
    );
  }

  List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList(growable: false)
      : const <Map<String, dynamic>>[];

  String _day(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
