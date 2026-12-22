import 'hr_employee_case.dart';

abstract interface class HrEmployeeCaseRepository {
  Future<HrEmployeeCaseHistory> load(String staffId);

  Future<void> create({
    required String staffId,
    required String recordType,
    required DateTime recordedOn,
    required String title,
    required String details,
    String? sourceReference,
  });

  Future<void> resolve({
    required String recordId,
    required String outcome,
    required String resolutionNote,
  });
}
