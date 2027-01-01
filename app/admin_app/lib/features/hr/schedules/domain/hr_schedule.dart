class HrSchedule {
  const HrSchedule({
    required this.id,
    required this.staffId,
    required this.staffName,
    required this.branchId,
    required this.branchName,
    required this.start,
    required this.end,
    required this.breakMinutes,
    required this.status,
    this.note = '',
    this.approvedLeaveConflict = false,
    this.ramadanLimitApplies = false,
    this.ramadanWorkHourStandard,
    this.breakSegments = const [],
  });

  final String id;
  final String staffId;
  final String staffName;
  final String branchId;
  final String branchName;
  final DateTime start;
  final DateTime end;
  final int breakMinutes;
  final String status;
  final String note;
  final bool approvedLeaveConflict;
  final bool ramadanLimitApplies;
  final String? ramadanWorkHourStandard;
  final List<HrScheduleBreakSegment> breakSegments;

  factory HrSchedule.fromJson(Map<String, dynamic> json) => HrSchedule(
    id: '${json['id'] ?? ''}',
    staffId: '${json['staff_id'] ?? ''}',
    staffName: '${json['staff_name'] ?? ''}',
    branchId: '${json['branch_id'] ?? ''}',
    branchName: '${json['branch_name_en'] ?? json['branch_name_ar'] ?? ''}',
    start:
        DateTime.tryParse('${json['scheduled_start'] ?? ''}') ?? DateTime.now(),
    end: DateTime.tryParse('${json['scheduled_end'] ?? ''}') ?? DateTime.now(),
    breakMinutes: int.tryParse('${json['break_minutes'] ?? 0}') ?? 0,
    status: '${json['status'] ?? 'draft'}',
    note: '${json['note'] ?? ''}',
    approvedLeaveConflict: json['approved_leave_conflict'] == true,
    ramadanLimitApplies: json['ramadan_limit_applies'] == true,
    ramadanWorkHourStandard: json['ramadan_work_hour_standard']?.toString(),
    breakSegments: (json['break_segments'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (value) =>
              HrScheduleBreakSegment.fromJson(Map<String, dynamic>.from(value)),
        )
        .toList(growable: false),
  );
}

class HrScheduleBreakSegment {
  const HrScheduleBreakSegment({
    required this.offsetMinutes,
    required this.durationMinutes,
  });

  final int offsetMinutes;
  final int durationMinutes;

  factory HrScheduleBreakSegment.fromJson(Map<String, dynamic> json) =>
      HrScheduleBreakSegment(
        offsetMinutes: int.tryParse('${json['offset_minutes'] ?? 0}') ?? 0,
        durationMinutes: int.tryParse('${json['duration_minutes'] ?? 0}') ?? 0,
      );
}

class HrScheduleBranch {
  const HrScheduleBranch(this.id, this.nameAr, this.nameEn);
  final String id;
  final String nameAr;
  final String nameEn;

  factory HrScheduleBranch.fromJson(Map<String, dynamic> json) =>
      HrScheduleBranch(
        '${json['id'] ?? ''}',
        '${json['name_ar'] ?? ''}',
        '${json['name_en'] ?? ''}',
      );
}

class HrWeeklyRestViolation {
  const HrWeeklyRestViolation({
    required this.staffId,
    required this.staffName,
    required this.weekStart,
    this.reviewedAt,
    this.reviewedByName,
    this.reviewNote,
  });

  final String staffId;
  final String staffName;
  final DateTime weekStart;
  final DateTime? reviewedAt;
  final String? reviewedByName;
  final String? reviewNote;
  bool get isReviewed => reviewedAt != null;

  HrWeeklyRestViolation withReview(Map<String, dynamic> json) =>
      HrWeeklyRestViolation(
        staffId: staffId,
        staffName: staffName,
        weekStart: weekStart,
        reviewedAt: DateTime.tryParse('${json['reviewed_at'] ?? ''}'),
        reviewedByName: json['reviewed_by_name']?.toString(),
        reviewNote: json['review_note']?.toString(),
      );

  factory HrWeeklyRestViolation.fromJson(Map<String, dynamic> json) =>
      HrWeeklyRestViolation(
        staffId: '${json['staff_id'] ?? ''}',
        staffName: '${json['staff_name'] ?? ''}',
        weekStart:
            DateTime.tryParse('${json['week_start'] ?? ''}') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        reviewedAt: DateTime.tryParse('${json['reviewed_at'] ?? ''}'),
        reviewedByName: json['reviewed_by_name']?.toString(),
        reviewNote: json['review_note']?.toString(),
      );
}

class HrWeeklyRestSubstitutionNotice {
  const HrWeeklyRestSubstitutionNotice({
    required this.id,
    required this.staffId,
    required this.staffName,
    required this.branchId,
    required this.alternativeWeekday,
    required this.effectiveFrom,
    required this.labourOfficeNotifiedOn,
    required this.labourOfficeReference,
    this.effectiveUntil,
  });

  final String id;
  final String staffId;
  final String staffName;
  final String branchId;
  final int alternativeWeekday;
  final DateTime effectiveFrom;
  final DateTime? effectiveUntil;
  final DateTime labourOfficeNotifiedOn;
  final String labourOfficeReference;

  HrWeeklyRestSubstitutionNotice withEndDate(DateTime value) =>
      HrWeeklyRestSubstitutionNotice(
        id: id,
        staffId: staffId,
        staffName: staffName,
        branchId: branchId,
        alternativeWeekday: alternativeWeekday,
        effectiveFrom: effectiveFrom,
        effectiveUntil: value,
        labourOfficeNotifiedOn: labourOfficeNotifiedOn,
        labourOfficeReference: labourOfficeReference,
      );

  factory HrWeeklyRestSubstitutionNotice.fromJson(Map<String, dynamic> json) =>
      HrWeeklyRestSubstitutionNotice(
        id: '${json['id'] ?? ''}',
        staffId: '${json['staff_id'] ?? ''}',
        staffName: '${json['staff_name'] ?? ''}',
        branchId: '${json['branch_id'] ?? ''}',
        alternativeWeekday:
            int.tryParse('${json['alternative_weekday'] ?? 0}') ?? 0,
        effectiveFrom:
            DateTime.tryParse('${json['effective_from'] ?? ''}') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        effectiveUntil: DateTime.tryParse('${json['effective_until'] ?? ''}'),
        labourOfficeNotifiedOn:
            DateTime.tryParse('${json['labour_office_notified_on'] ?? ''}') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        labourOfficeReference: '${json['labour_office_reference'] ?? ''}',
      );
}

class HrWeeklyRestNoticeDocument {
  const HrWeeklyRestNoticeDocument({required this.id, required this.title});

  final String id;
  final String title;
}

class HrWeeklyRestAccumulationApproval {
  const HrWeeklyRestAccumulationApproval({
    required this.id,
    required this.staffId,
    required this.staffName,
    required this.branchId,
    required this.from,
    required this.until,
    required this.arrivalAtNearestCity,
    required this.returnedToNearestCity,
    required this.locality,
    required this.ministryReference,
    required this.accumulatedWeeks,
  });

  final String id;
  final String staffId;
  final String staffName;
  final String branchId;
  final DateTime from;
  final DateTime until;
  final DateTime arrivalAtNearestCity;
  final DateTime returnedToNearestCity;
  final String locality;
  final String ministryReference;
  final int accumulatedWeeks;

  factory HrWeeklyRestAccumulationApproval.fromJson(
    Map<String, dynamic> json,
  ) => HrWeeklyRestAccumulationApproval(
    id: '${json['id'] ?? ''}',
    staffId: '${json['staff_id'] ?? ''}',
    staffName: '${json['staff_name'] ?? ''}',
    branchId: '${json['branch_id'] ?? ''}',
    from:
        DateTime.tryParse('${json['effective_from'] ?? ''}') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    until:
        DateTime.tryParse('${json['effective_until'] ?? ''}') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    arrivalAtNearestCity:
        DateTime.tryParse('${json['nearest_city_arrival_at'] ?? ''}')
            ?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
    returnedToNearestCity:
        DateTime.tryParse('${json['nearest_city_return_at'] ?? ''}')
            ?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
    locality: '${json['remote_locality'] ?? ''}',
    ministryReference: '${json['ministry_reference'] ?? ''}',
    accumulatedWeeks:
        int.tryParse('${json['accumulated_rest_weeks'] ?? 0}') ?? 0,
  );
}

class HrWeeklyRestAccumulationDocument {
  const HrWeeklyRestAccumulationDocument({
    required this.id,
    required this.title,
    required this.documentKey,
  });
  final String id;
  final String title;
  final String documentKey;
}

class HrArticle106Evidence {
  const HrArticle106Evidence({
    required this.id,
    required this.staffId,
    required this.staffName,
    required this.branchId,
    required this.caseType,
    required this.from,
    required this.until,
    required this.days,
    required this.reference,
    required this.reason,
  });
  final String id;
  final String staffId;
  final String staffName;
  final String branchId;
  final String caseType;
  final DateTime from;
  final DateTime until;
  final int days;
  final String reference;
  final String reason;

  factory HrArticle106Evidence.fromJson(Map<String, dynamic> json) =>
      HrArticle106Evidence(
        id: '${json['id'] ?? ''}',
        staffId: '${json['staff_id'] ?? ''}',
        staffName: '${json['staff_name'] ?? ''}',
        branchId: '${json['branch_id'] ?? ''}',
        caseType: '${json['case_type'] ?? ''}',
        from:
            DateTime.tryParse('${json['effective_from'] ?? ''}') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        until:
            DateTime.tryParse('${json['effective_until'] ?? ''}') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        days: int.tryParse('${json['exception_days'] ?? 0}') ?? 0,
        reference: '${json['case_reference'] ?? ''}',
        reason: '${json['case_reason'] ?? ''}',
      );
}

class HrArticle106Document {
  const HrArticle106Document({
    required this.id,
    required this.title,
    required this.documentKey,
  });
  final String id;
  final String title;
  final String documentKey;
}

class HrStaffAlert {
  const HrStaffAlert({
    required this.id,
    required this.staffName,
    required this.weekStart,
    required this.titleAr,
    required this.titleEn,
    required this.bodyAr,
    required this.bodyEn,
    this.readAt,
  });

  final String id;
  final String staffName;
  final DateTime weekStart;
  final String titleAr;
  final String titleEn;
  final String bodyAr;
  final String bodyEn;
  final DateTime? readAt;

  bool get isRead => readAt != null;
  factory HrStaffAlert.fromJson(Map<String, dynamic> json) => HrStaffAlert(
    id: '${json['id'] ?? ''}',
    staffName: '${json['staff_name'] ?? ''}',
    weekStart:
        DateTime.tryParse('${json['week_start'] ?? ''}') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    titleAr: '${json['title_ar'] ?? ''}',
    titleEn: '${json['title_en'] ?? ''}',
    bodyAr: '${json['body_ar'] ?? ''}',
    bodyEn: '${json['body_en'] ?? ''}',
    readAt: DateTime.tryParse('${json['read_at'] ?? ''}'),
  );
}

class HrActualBreakViolation {
  const HrActualBreakViolation({
    required this.sessionId,
    required this.staffId,
    required this.staffName,
    required this.workDate,
    required this.reasonCode,
  });

  final String sessionId;
  final String staffId;
  final String staffName;
  final DateTime workDate;
  final String reasonCode;

  factory HrActualBreakViolation.fromJson(Map<String, dynamic> json) =>
      HrActualBreakViolation(
        sessionId: '${json['session_id'] ?? ''}',
        staffId: '${json['staff_id'] ?? ''}',
        staffName: '${json['staff_name'] ?? ''}',
        workDate:
            DateTime.tryParse('${json['local_date'] ?? ''}') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        reasonCode: '${json['reason_code'] ?? ''}',
      );
}

class HrActualWorkHourOverage {
  const HrActualWorkHourOverage({
    required this.staffId,
    required this.staffName,
    required this.periodStart,
    required this.basis,
    required this.recordedMinutes,
    required this.limitMinutes,
  });

  final String staffId;
  final String staffName;
  final DateTime periodStart;
  final String basis;
  final int recordedMinutes;
  final int limitMinutes;

  factory HrActualWorkHourOverage.fromJson(Map<String, dynamic> json) =>
      HrActualWorkHourOverage(
        staffId: '${json['staff_id'] ?? ''}',
        staffName: '${json['staff_name'] ?? ''}',
        periodStart:
            DateTime.tryParse('${json['period_start'] ?? ''}') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        basis: '${json['basis'] ?? ''}',
        recordedMinutes: (json['recorded_minutes'] as num?)?.toInt() ?? 0,
        limitMinutes: (json['limit_minutes'] as num?)?.toInt() ?? 0,
      );
}

class HrActualWorkHoursAudit {
  const HrActualWorkHoursAudit({
    this.configured = false,
    this.basis,
    this.overages = const [],
  });

  final bool configured;
  final String? basis;
  final List<HrActualWorkHourOverage> overages;

  factory HrActualWorkHoursAudit.fromJson(Map<String, dynamic> json) =>
      HrActualWorkHoursAudit(
        configured: json['configured'] == true,
        basis: json['basis'] as String?,
        overages: (json['items'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map(
              (item) => HrActualWorkHourOverage.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList(growable: false),
      );
}

class HrScheduleEmployee {
  const HrScheduleEmployee(
    this.id,
    this.name, {
    this.accountStatus = 'active',
    this.employmentStatus = 'active',
  });
  final String id;
  final String name;
  final String accountStatus;
  final String employmentStatus;

  bool get canBeScheduled =>
      id.isNotEmpty &&
      accountStatus == 'active' &&
      employmentStatus != 'terminated';

  factory HrScheduleEmployee.fromJson(Map<String, dynamic> json) =>
      HrScheduleEmployee(
        '${json['staff_id'] ?? ''}',
        '${json['full_name'] ?? json['email'] ?? ''}',
        accountStatus: '${json['account_status'] ?? 'active'}',
        employmentStatus: '${json['employment_status'] ?? 'active'}',
      );
}

/// A reusable weekly work pattern. Actual employee shifts are generated from
/// this pattern for a chosen employee and effective date range.
class HrShiftTemplate {
  const HrShiftTemplate({
    required this.id,
    required this.name,
    required this.startMinute,
    required this.endMinute,
    required this.breakMinutes,
    required this.weekdays,
    this.branchId,
    this.isArchived = false,
  });

  final String id;
  final String name;
  final int startMinute;
  final int endMinute;
  final int breakMinutes;
  final List<int> weekdays;
  final String? branchId;
  final bool isArchived;

  factory HrShiftTemplate.fromJson(Map<String, dynamic> json) {
    final rawWeekdays = json['weekdays'];
    return HrShiftTemplate(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      startMinute: int.tryParse('${json['start_minute'] ?? 0}') ?? 0,
      endMinute: int.tryParse('${json['end_minute'] ?? 0}') ?? 0,
      breakMinutes: int.tryParse('${json['break_minutes'] ?? 0}') ?? 0,
      weekdays: rawWeekdays is List
          ? rawWeekdays
                .map((value) => int.tryParse('$value'))
                .whereType<int>()
                .toList(growable: false)
          : const <int>[],
      branchId: json['branch_id']?.toString(),
      isArchived: json['is_archived'] == true,
    );
  }
}
