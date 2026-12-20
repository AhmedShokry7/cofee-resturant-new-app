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
