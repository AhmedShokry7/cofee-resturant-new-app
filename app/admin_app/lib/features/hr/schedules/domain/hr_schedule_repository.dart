import 'hr_schedule.dart';

abstract interface class HrScheduleRepository {
  Future<(List<HrScheduleBranch>, List<HrScheduleEmployee>)> loadReference({
    required bool canReadEmployees,
  });
  Future<List<HrSchedule>> loadSchedules({
    required DateTime from,
    required DateTime to,
    String? branchId,
  });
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
  });
  Future<void> setStatus(String id, String status);
}

abstract interface class HrRecurringScheduleRepository {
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
  });
}

abstract interface class HrShiftTemplateRepository {
  Future<List<HrShiftTemplate>> loadShiftTemplates();
  Future<HrShiftTemplate> saveShiftTemplate({
    String? id,
    required String name,
    required String branchId,
    required List<int> weekdays,
    required DateTime startTime,
    required DateTime endTime,
    required int breakMinutes,
  });
  Future<void> archiveShiftTemplate(String id);
}

abstract interface class HrWeeklyRestAuditRepository {
  Future<List<HrStaffAlert>> loadStaffAlerts();
  Future<bool> markStaffAlertRead(String alertId, {bool isRead = true});
  Future<List<HrWeeklyRestViolation>> loadWeeklyRestViolations({
    required DateTime from,
    required DateTime to,
    String? branchId,
  });
  Future<List<HrActualBreakViolation>> loadActualBreakViolations({
    required DateTime from,
    required DateTime to,
    String? branchId,
  });
  Future<HrActualWorkHoursAudit> loadActualWorkHoursAudit({
    required DateTime from,
    required DateTime to,
    String? branchId,
  });
  Future<Map<String, dynamic>> reviewWeeklyRest({
    required String staffId,
    required DateTime weekStart,
    required String note,
  });
  Future<List<HrWeeklyRestSubstitutionNotice>> loadWeeklyRestSubstitutions({
    required DateTime from,
    required DateTime to,
    String? branchId,
  });
  Future<List<HrWeeklyRestNoticeDocument>> loadWeeklyRestNoticeDocuments(
    String staffId,
  );
  Future<HrWeeklyRestSubstitutionNotice> recordWeeklyRestSubstitution({
    required String staffId,
    required String branchId,
    required int alternativeWeekday,
    required DateTime effectiveFrom,
    DateTime? effectiveUntil,
    required DateTime notifiedOn,
    required String noticeReference,
    required String noticeDocumentId,
  });
  Future<DateTime> endWeeklyRestSubstitution({
    required String noticeId,
    required DateTime effectiveUntil,
  });
}

abstract interface class HrArticle105Repository {
  Future<List<HrWeeklyRestAccumulationApproval>> loadArticle105Approvals({
    required DateTime from,
    required DateTime to,
    String? branchId,
  });
  Future<List<HrWeeklyRestAccumulationDocument>> loadArticle105Documents(
    String staffId,
  );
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
  });
}

abstract interface class HrArticle106Repository {
  Future<List<HrArticle106Evidence>> loadArticle106Evidence({
    required DateTime from,
    required DateTime to,
    String? branchId,
  });
  Future<List<HrArticle106Document>> loadArticle106Documents(String staffId);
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
  });
}

abstract interface class HrOvertimeAssignmentRepository {
  Future<void> issueOvertimeAssignment({
    required String staffId,
    required String branchId,
    required DateTime workDate,
    required double plannedHours,
    required String reason,
  });
}
