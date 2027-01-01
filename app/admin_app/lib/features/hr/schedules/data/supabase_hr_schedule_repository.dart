import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/core/services/supabase_service.dart';

import '../domain/hr_schedule.dart';
import '../domain/hr_schedule_repository.dart';

class SupabaseHrScheduleRepository
    implements
        HrScheduleRepository,
        HrRecurringScheduleRepository,
        HrShiftTemplateRepository,
        HrWeeklyRestAuditRepository,
        HrArticle105Repository,
        HrArticle106Repository,
        HrOvertimeAssignmentRepository {
  SupabaseHrScheduleRepository({this.supabaseClient});
  final SupabaseClient? supabaseClient;
  SupabaseClient get client => supabaseClient ?? SupabaseService.client;

  @override
  Future<(List<HrScheduleBranch>, List<HrScheduleEmployee>)> loadReference({
    required bool canReadEmployees,
  }) async {
    final raw = await client.rpc('admin_hr_reference');
    final reference = _asMap(raw);
    final branches = _rows(reference['branches'])
        .map(HrScheduleBranch.fromJson)
        .where((e) => e.id.isNotEmpty)
        .toList(growable: false);
    final employees = canReadEmployees
        ? _rows(
                await client.rpc(
                  'admin_hr_employees',
                  params: {
                    'p_search': null,
                    'p_branch_id': null,
                    'p_status': null,
                    'p_department': null,
                  },
                ),
              )
              .map(HrScheduleEmployee.fromJson)
              .where((employee) => employee.canBeScheduled)
              .toList(growable: false)
        : const <HrScheduleEmployee>[];
    return (branches, employees);
  }

  @override
  Future<void> issueOvertimeAssignment({
    required String staffId,
    required String branchId,
    required DateTime workDate,
    required double plannedHours,
    required String reason,
  }) async {
    await client.rpc(
      'admin_hr_issue_overtime_assignment',
      params: {
        'p_staff_id': staffId,
        'p_branch_id': branchId,
        'p_work_date': _day(workDate),
        'p_planned_hours': plannedHours,
        'p_reason': reason,
      },
    );
  }

  @override
  Future<List<HrSchedule>> loadSchedules({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => _rows(
    await client.rpc(
      'admin_hr_schedules',
      params: {
        'p_from': _day(from),
        'p_to': _day(to),
        'p_branch_id': branchId,
        'p_staff_id': null,
      },
    ),
  ).map(HrSchedule.fromJson).toList(growable: false);

  @override
  Future<List<HrStaffAlert>> loadStaffAlerts() async => _rows(
    await client.rpc(
      'admin_hr_staff_alerts',
      params: {'p_unread_only': true, 'p_limit': 50},
    ),
  ).map(HrStaffAlert.fromJson).toList(growable: false);

  @override
  Future<bool> markStaffAlertRead(String alertId, {bool isRead = true}) async =>
      await client.rpc(
        'admin_hr_mark_staff_alert_read',
        params: {'p_alert_id': alertId, 'p_is_read': isRead},
      ) ==
      true;

  @override
  Future<List<HrWeeklyRestViolation>> loadWeeklyRestViolations({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => _rows(
    await client.rpc(
      'admin_hr_weekly_rest_violations',
      params: {'p_from': _day(from), 'p_to': _day(to), 'p_branch_id': branchId},
    ),
  ).map(HrWeeklyRestViolation.fromJson).toList(growable: false);

  @override
  Future<Map<String, dynamic>> reviewWeeklyRest({
    required String staffId,
    required DateTime weekStart,
    required String note,
  }) async {
    final result = await client.rpc(
      'admin_hr_review_weekly_rest',
      params: {
        'p_staff_id': staffId,
        'p_week_start': _day(weekStart),
        'p_review_note': note,
      },
    );
    return result is Map ? Map<String, dynamic>.from(result) : const {};
  }

  @override
  Future<List<HrWeeklyRestSubstitutionNotice>> loadWeeklyRestSubstitutions({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => _rows(
    await client.rpc(
      'admin_hr_weekly_rest_substitutions',
      params: {'p_from': _day(from), 'p_to': _day(to), 'p_branch_id': branchId},
    ),
  ).map(HrWeeklyRestSubstitutionNotice.fromJson).toList(growable: false);

  @override
  Future<List<HrWeeklyRestNoticeDocument>> loadWeeklyRestNoticeDocuments(
    String staffId,
  ) async {
    final raw = await client.rpc(
      'admin_hr_employee_documents',
      params: {'p_staff_id': staffId},
    );
    final documents = _rows(_asMap(raw)['documents']);
    return documents
        .where(
          (document) =>
              document['document_key'] == 'weekly_rest_day_notice' &&
              document['status'] == 'active',
        )
        .map(
          (document) => HrWeeklyRestNoticeDocument(
            id: '${document['id'] ?? ''}',
            title: '${document['title'] ?? document['file_name'] ?? ''}',
          ),
        )
        .where((document) => document.id.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<HrWeeklyRestSubstitutionNotice> recordWeeklyRestSubstitution({
    required String staffId,
    required String branchId,
    required int alternativeWeekday,
    required DateTime effectiveFrom,
    DateTime? effectiveUntil,
    required DateTime notifiedOn,
    required String noticeReference,
    required String noticeDocumentId,
  }) async {
    final result = await client.rpc(
      'admin_hr_record_weekly_rest_substitution',
      params: {
        'p_staff_id': staffId,
        'p_branch_id': branchId,
        'p_alternative_weekday': alternativeWeekday,
        'p_effective_from': _day(effectiveFrom),
        'p_effective_until': effectiveUntil == null
            ? null
            : _day(effectiveUntil),
        'p_labour_office_notified_on': _day(notifiedOn),
        'p_labour_office_reference': noticeReference.trim(),
        'p_notice_document_id': noticeDocumentId,
        'p_religious_duties_enabled': true,
      },
    );
    return HrWeeklyRestSubstitutionNotice.fromJson(_asMap(result));
  }

  @override
  Future<DateTime> endWeeklyRestSubstitution({
    required String noticeId,
    required DateTime effectiveUntil,
  }) async {
    final result = _asMap(
      await client.rpc(
        'admin_hr_end_weekly_rest_substitution',
        params: {
          'p_notice_id': noticeId,
          'p_effective_until': _day(effectiveUntil),
        },
      ),
    );
    final endDate = DateTime.tryParse('${result['effective_until'] ?? ''}');
    if (endDate == null) {
      throw const FormatException('Invalid weekly-rest substitution end date');
    }
    return endDate;
  }

  @override
  Future<List<HrWeeklyRestAccumulationApproval>> loadArticle105Approvals({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => _rows(
    await client.rpc(
      'admin_hr_weekly_rest_accumulation_approvals',
      params: {'p_from': _day(from), 'p_to': _day(to), 'p_branch_id': branchId},
    ),
  ).map(HrWeeklyRestAccumulationApproval.fromJson).toList(growable: false);

  @override
  Future<List<HrWeeklyRestAccumulationDocument>> loadArticle105Documents(
    String staffId,
  ) async {
    final raw = await client.rpc(
      'admin_hr_employee_documents',
      params: {'p_staff_id': staffId},
    );
    return _rows(_asMap(raw)['documents'])
        .where(
          (document) =>
              document['status'] == 'active' &&
              const {
                'weekly_rest_accumulation_worker_agreement',
                'weekly_rest_accumulation_ministry_approval',
              }.contains(document['document_key']),
        )
        .map(
          (document) => HrWeeklyRestAccumulationDocument(
            id: '${document['id'] ?? ''}',
            title: '${document['title'] ?? document['file_name'] ?? ''}',
            documentKey: '${document['document_key'] ?? ''}',
          ),
        )
        .where((document) => document.id.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<HrWeeklyRestAccumulationApproval> recordArticle105Approval({
    required String staffId,
    required String branchId,
    required DateTime from,
    required DateTime until,
    required DateTime arrivalAtNearestCity,
    required DateTime returnedToNearestCity,
    required String locality,
    required String agreementDocumentId,
    required String ministryDocumentId,
    required String ministryReference,
    required int accumulatedWeeks,
  }) async {
    final result = await client.rpc(
      'admin_hr_record_weekly_rest_accumulation_approval',
      params: {
        'p_staff_id': staffId,
        'p_branch_id': branchId,
        'p_effective_from': _day(from),
        'p_effective_until': _day(until),
        'p_nearest_city_arrival_at': arrivalAtNearestCity.toIso8601String(),
        'p_nearest_city_return_at': returnedToNearestCity.toIso8601String(),
        'p_remote_locality': locality.trim(),
        'p_worker_agreement_document_id': agreementDocumentId,
        'p_ministry_approval_document_id': ministryDocumentId,
        'p_ministry_reference': ministryReference.trim(),
        'p_accumulated_rest_weeks': accumulatedWeeks,
        'p_continuous_work_confirmed': true,
      },
    );
    return HrWeeklyRestAccumulationApproval.fromJson(_asMap(result));
  }

  @override
  Future<List<HrArticle106Evidence>> loadArticle106Evidence({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => _rows(
    await client.rpc(
      'admin_hr_article106_evidence',
      params: {'p_from': _day(from), 'p_to': _day(to), 'p_branch_id': branchId},
    ),
  ).map(HrArticle106Evidence.fromJson).toList(growable: false);

  @override
  Future<List<HrArticle106Document>> loadArticle106Documents(
    String staffId,
  ) async {
    final raw = await client.rpc(
      'admin_hr_employee_documents',
      params: {'p_staff_id': staffId},
    );
    const keys = {
      'article106_annual_operations',
      'article106_prevent_accident_or_loss',
      'article106_unusual_workload',
      'article106_seasonal_event',
    };
    return _rows(_asMap(raw)['documents'])
        .where(
          (d) => d['status'] == 'active' && keys.contains(d['document_key']),
        )
        .map(
          (d) => HrArticle106Document(
            id: '${d['id'] ?? ''}',
            title: '${d['title'] ?? d['file_name'] ?? ''}',
            documentKey: '${d['document_key'] ?? ''}',
          ),
        )
        .where((d) => d.id.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<HrArticle106Evidence> recordArticle106Evidence({
    required String staffId,
    required String branchId,
    required String caseType,
    required DateTime from,
    required DateTime until,
    required int days,
    required String documentId,
    required String reference,
    required String reason,
  }) async => HrArticle106Evidence.fromJson(
    _asMap(
      await client.rpc(
        'admin_hr_record_article106_evidence',
        params: {
          'p_staff_id': staffId,
          'p_branch_id': branchId,
          'p_case_type': caseType,
          'p_effective_from': _day(from),
          'p_effective_until': _day(until),
          'p_exception_days': days,
          'p_evidence_document_id': documentId,
          'p_case_reference': reference.trim(),
          'p_case_reason': reason.trim(),
        },
      ),
    ),
  );

  @override
  Future<List<HrActualBreakViolation>> loadActualBreakViolations({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => _rows(
    await client.rpc(
      'admin_hr_actual_break_violations',
      params: {'p_from': _day(from), 'p_to': _day(to), 'p_branch_id': branchId},
    ),
  ).map(HrActualBreakViolation.fromJson).toList(growable: false);

  @override
  Future<HrActualWorkHoursAudit> loadActualWorkHoursAudit({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async => HrActualWorkHoursAudit.fromJson(
    _asMap(
      await client.rpc(
        'admin_hr_actual_work_hours_audit',
        params: {
          'p_from': _day(from),
          'p_to': _day(to),
          'p_branch_id': branchId,
        },
      ),
    ),
  );

  @override
  Future<void> saveSchedule({
    required String staffId,
    required String branchId,
    required DateTime start,
    required DateTime end,
    required int breakMinutes,
    required String status,
    required String note,
    bool applyRamadanLimit = false,
    String ramadanWorkHourStandard = 'daily',
    String? id,
  }) async {
    await client.rpc(
      applyRamadanLimit
          ? 'admin_hr_save_schedule_with_ramadan_limit'
          : 'admin_hr_save_schedule',
      params: {
        'p_staff_id': staffId,
        'p_branch_id': branchId,
        'p_start': start.toUtc().toIso8601String(),
        'p_end': end.toUtc().toIso8601String(),
        'p_break_minutes': breakMinutes,
        'p_status': status,
        'p_note': note,
        'p_id': id,
        if (applyRamadanLimit) 'p_ramadan_standard': ramadanWorkHourStandard,
      },
    );
  }

  @override
  Future<int> assignShiftTemplate({
    required String templateId,
    required List<String> staffIds,
    required String branchId,
    required DateTime from,
    required DateTime to,
    required String status,
    required String note,
    bool applyRamadanLimit = false,
    String ramadanWorkHourStandard = 'daily',
  }) async {
    final result = await client.rpc(
      applyRamadanLimit
          ? 'admin_hr_assign_shift_template_with_ramadan_limit'
          : 'admin_hr_assign_shift_template',
      params: {
        'p_template_id': templateId,
        'p_staff_ids': staffIds,
        'p_branch_id': branchId,
        'p_from': _day(from),
        'p_to': _day(to),
        'p_status': status,
        'p_note': note.trim().isEmpty ? null : note.trim(),
        if (applyRamadanLimit) 'p_ramadan_standard': ramadanWorkHourStandard,
      },
    );
    if (result is Map) {
      return int.tryParse('${result['created_count'] ?? ''}') ?? 0;
    }
    return 0;
  }

  @override
  Future<List<HrShiftTemplate>> loadShiftTemplates() async => _rows(
    await client.rpc(
      'admin_hr_shift_templates',
      params: {'p_branch_id': null, 'p_include_archived': false},
    ),
  ).map(HrShiftTemplate.fromJson).toList(growable: false);

  @override
  Future<HrShiftTemplate> saveShiftTemplate({
    String? id,
    required String name,
    required String branchId,
    required List<int> weekdays,
    required DateTime startTime,
    required DateTime endTime,
    required int breakMinutes,
  }) async {
    final result = await client.rpc(
      'admin_hr_save_schedule_template',
      params: {
        'p_id': id,
        'p_name': name.trim(),
        'p_branch_id': branchId,
        'p_weekdays': weekdays,
        'p_start_minute': startTime.hour * 60 + startTime.minute,
        'p_end_minute': endTime.hour * 60 + endTime.minute,
        'p_break_minutes': breakMinutes,
      },
    );
    return HrShiftTemplate.fromJson(_asMap(result));
  }

  @override
  Future<void> archiveShiftTemplate(String id) async {
    await client.rpc('admin_hr_archive_shift_template', params: {'p_id': id});
  }

  @override
  Future<void> setStatus(String id, String status) async {
    await client.rpc(
      'admin_hr_set_schedule_status',
      params: {'p_id': id, 'p_status': status},
    );
  }

  static String _day(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  static Map<String, dynamic> _asMap(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value.whereType<Map>().map(Map<String, dynamic>.from).toList()
      : const [];
}
