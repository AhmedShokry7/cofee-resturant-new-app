import '../models/hr_finance_models.dart';

abstract interface class HrFinanceRepository {
  Future<List<HrAdvance>> loadAdvances();
  Future<List<HrAdjustment>> loadAdjustments();
  Future<List<HrDiscrepancy>> loadDiscrepancies();
  Future<List<HrFinanceEmployee>> loadEmployees();
  Future<Map<String, dynamic>> loadOvertimeBasis(String staffId, String date);
  Future<Map<String, dynamic>> loadOvertimeAnnualUsage(
    String staffId,
    int year,
  );
  Future<List<Map<String, dynamic>>> loadOvertimeConsentDocuments(
    String staffId,
    String date,
  );
  Future<List<Map<String, dynamic>>> loadOvertimeAssignments(
    String staffId,
    String date,
  );
  Future<List<Map<String, dynamic>>> loadDeductionConsentDocuments(
    String staffId,
  );
  Future<List<Map<String, dynamic>>> loadDamageEvidenceDocuments(
    String staffId,
  );
  Future<List<Map<String, dynamic>>> loadArticle91NoticeDocuments(
    String staffId,
  );
  Future<void> recordArticle91NoticeEvidence({
    required String discrepancyId,
    required String notifiedAt,
    required String deliveryMethod,
    required String deliveryDocumentId,
  });
  Future<List<Map<String, dynamic>>> loadCourtJudgmentDocuments(String staffId);
  Future<List<Map<String, dynamic>>> loadRefundPaymentDocuments(String staffId);
  Future<bool> loadCashierDeductionEnabled();
  Future<void> reviewAdvance(
    String id,
    bool approve,
    double? installment,
    String? note,
  );
  Future<void> disburseAdvance(String id, String? note);
  Future<void> cancelAdvance(String id, String? note);
  Future<void> createAdjustment(
    String staffId,
    String kind,
    double amount,
    String reason,
    String? date, {
    String? consentDocumentId,
    String? overtimeWorkerConsentEventId,
    String? overtimeAssignmentId,
    double? quantity,
  });
  Future<void> reviewAdjustment(String id, bool approve, String? note);
  Future<void> reverseAdjustment(String id, String reason);
  Future<void> reviewDamageDeductionAppeal(String appealId, String note);
  Future<void> recordDamageCourtJudgment({
    required String adjustmentId,
    required String judgmentDate,
    required double employerAwardAmount,
    required String judgmentDocumentId,
    required String note,
  });
  Future<void> recordDamageRefundPayment({
    required String judgmentId,
    required double amount,
    required String paidOn,
    required String paymentDocumentId,
    required String note,
  });
  Future<void> reviewDiscrepancy({
    required String id,
    required String action,
    String? note,
    String? evidence,
    String? attributedStaffId,
    double? deductionAmount,
    String? liabilityDocumentId,
    String? liabilityBasis,
    bool? thirdPartyFault,
    bool? forceMajeure,
    String? workerNotifiedAt,
  });
}
