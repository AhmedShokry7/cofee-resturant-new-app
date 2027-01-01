import 'hr_payroll_models.dart';

abstract interface class HrPayrollRepository {
  Future<List<HrPayrollRun>> loadRuns();
  Future<HrJson> exportRun(String id);
  Future<HrJson> loadWpsReadiness(String id);
  Future<HrJson> generateWpsFile({
    required String runId,
    required String fileReference,
    required DateTime valueDate,
  });
  Future<HrJson?> loadWpsEmployeeProfile(String staffId);
  Future<HrJson?> loadWpsEstablishmentProfile();
  Future<void> saveWpsEmployeeProfile({
    required String staffId,
    required String bankCode,
    required String bankName,
    required String iban,
    required String legalName,
    required String idKind,
    required String idNumber,
  });
  Future<void> saveWpsEstablishmentProfile({
    required String bankDestinationCode,
    required String establishmentBankId,
    required String molEstablishmentId,
    required String bankIban,
  });
  Future<HrJson> loadRun(String id, {bool includeAttendanceReview = false});
  Future<HrPayrollPreview> preview(
    int year,
    int month, {
    bool includeAttendanceData = true,
    bool includeAttendanceReview = true,
  });
  Future<HrJson> recordAttendanceReview(int year, int month, String note);
  Future<void> generate(int year, int month, String? note);
  Future<void> approve(String runId, String? note);
  Future<void> markPaid(String runId, String? reference);
  Future<void> cancel(String runId, String reason);
  Future<void> closePeriod(String runId, String? note);
  Future<void> correction({
    required String statementId,
    required String kind,
    required double amount,
    required String reason,
    DateTime? effectiveDate,
  });
}
