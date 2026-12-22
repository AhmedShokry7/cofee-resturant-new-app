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
