import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/core/error/admin_error_message.dart';

import '../../di/hr_finance_dependencies.dart';
import '../../domain/models/hr_finance_models.dart';
import '../../domain/repositories/hr_finance_repository.dart';
import 'hr_finance_state.dart';

class HrFinanceCubit extends Cubit<HrFinanceState> {
  HrFinanceCubit({HrFinanceRepository? repository})
    : _repository = repository ?? HrFinanceDependencies.repository,
      super(const HrFinanceState());
  final HrFinanceRepository _repository;
  int _loadId = 0;
  bool _withEmployees = false;

  Future<void> load({bool loadEmployees = false}) async {
    _withEmployees = _withEmployees || loadEmployees;
    final id = ++_loadId;
    emit(
      state.copyWith(
        status: HrFinanceStatus.loading,
        clearError: true,
        clearBusy: true,
      ),
    );
    try {
      final values = await Future.wait<Object>([
        _repository.loadAdvances(),
        _repository.loadAdjustments(),
        _repository.loadDiscrepancies(),
        _repository.loadCashierDeductionEnabled(),
        if (_withEmployees)
          _repository.loadEmployees()
        else
          Future.value(<HrFinanceEmployee>[]),
      ]);
      if (!isClosed && id == _loadId) {
        emit(
          state.copyWith(
            status: HrFinanceStatus.ready,
            advances: values[0] as List<HrAdvance>,
            adjustments: values[1] as List<HrAdjustment>,
            discrepancies: values[2] as List<HrDiscrepancy>,
            cashierDeductionAllowed: values[3] as bool,
            employees: values[4] as List<HrFinanceEmployee>,
            clearError: true,
          ),
        );
      }
    } catch (error) {
      if (!isClosed && id == _loadId) {
        emit(
          state.copyWith(
            status: HrFinanceStatus.failure,
            error: adminErrorMessage(error),
          ),
        );
      }
    }
  }

  Future<bool> _perform(String id, Future<void> Function() action) async {
    emit(state.copyWith(busyId: id, clearError: true));
    try {
      await action();
      await load();
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(clearBusy: true, error: adminErrorMessage(error)));
      }
      return false;
    }
  }

  Future<bool> reviewAdvance(
    HrAdvance a,
    bool approve,
    double? installment,
    String? note,
  ) => _perform(
    a.id,
    () => _repository.reviewAdvance(a.id, approve, installment, note),
  );
  Future<bool> disburseAdvance(HrAdvance a, String? note) =>
      _perform(a.id, () => _repository.disburseAdvance(a.id, note));
  Future<bool> cancelAdvance(HrAdvance a, String? note) =>
      _perform(a.id, () => _repository.cancelAdvance(a.id, note));
  Future<bool> createAdjustment(
    String staffId,
    String kind,
    double amount,
    String reason,
    String? date, {
    String? consentDocumentId,
    String? overtimeWorkerConsentEventId,
    String? overtimeAssignmentId,
    double? quantity,
  }) => _perform(
    'create-adjustment',
    () => _repository.createAdjustment(
      staffId,
      kind,
      amount,
      reason,
      date,
      consentDocumentId: consentDocumentId,
      overtimeWorkerConsentEventId: overtimeWorkerConsentEventId,
      overtimeAssignmentId: overtimeAssignmentId,
      quantity: quantity,
    ),
  );
  Future<List<Map<String, dynamic>>> loadDeductionConsentDocuments(
    String staffId,
  ) => _repository.loadDeductionConsentDocuments(staffId);
  Future<List<Map<String, dynamic>>> loadDamageEvidenceDocuments(
    String staffId,
  ) => _repository.loadDamageEvidenceDocuments(staffId);
  Future<List<Map<String, dynamic>>> loadArticle91NoticeDocuments(
    String staffId,
  ) => _repository.loadArticle91NoticeDocuments(staffId);
  Future<List<Map<String, dynamic>>> loadCourtJudgmentDocuments(
    String staffId,
  ) => _repository.loadCourtJudgmentDocuments(staffId);
  Future<List<Map<String, dynamic>>> loadRefundPaymentDocuments(
    String staffId,
  ) => _repository.loadRefundPaymentDocuments(staffId);
  Future<Map<String, dynamic>> loadOvertimeBasis(String staffId, String date) =>
      _repository.loadOvertimeBasis(staffId, date);
  Future<Map<String, dynamic>> loadOvertimeAnnualUsage(
    String staffId,
    int year,
  ) => _repository.loadOvertimeAnnualUsage(staffId, year);
  Future<List<Map<String, dynamic>>> loadOvertimeConsentDocuments(
    String staffId,
    String date,
  ) => _repository.loadOvertimeConsentDocuments(staffId, date);
  Future<List<Map<String, dynamic>>> loadOvertimeAssignments(
    String staffId,
    String date,
  ) => _repository.loadOvertimeAssignments(staffId, date);
  Future<bool> reviewAdjustment(HrAdjustment a, bool approve, String? note) =>
      _perform(a.id, () => _repository.reviewAdjustment(a.id, approve, note));
  Future<bool> reverseAdjustment(HrAdjustment a, String reason) =>
      _perform(a.id, () => _repository.reverseAdjustment(a.id, reason));
  Future<bool> reviewDamageDeductionAppeal(
    HrAdjustment adjustment,
    String note,
  ) => _perform(
    adjustment.id,
    () => _repository.reviewDamageDeductionAppeal(adjustment.appealId!, note),
  );
  Future<bool> recordDamageCourtJudgment({
    required HrAdjustment adjustment,
    required String judgmentDate,
    required double employerAwardAmount,
    required String judgmentDocumentId,
    required String note,
  }) => _perform(
    adjustment.id,
    () => _repository.recordDamageCourtJudgment(
      adjustmentId: adjustment.id,
      judgmentDate: judgmentDate,
      employerAwardAmount: employerAwardAmount,
      judgmentDocumentId: judgmentDocumentId,
      note: note,
    ),
  );
  Future<bool> recordDamageRefundPayment({
    required HrAdjustment adjustment,
    required String judgmentId,
    required double amount,
    required String paidOn,
    required String paymentDocumentId,
    required String note,
  }) => _perform(
    adjustment.id,
    () => _repository.recordDamageRefundPayment(
      judgmentId: judgmentId,
      amount: amount,
      paidOn: paidOn,
      paymentDocumentId: paymentDocumentId,
      note: note,
    ),
  );
  Future<bool> reviewDiscrepancy(
    HrDiscrepancy d,
    String action, {
    String? note,
    String? evidence,
    String? attributedStaffId,
    double? deductionAmount,
    String? liabilityDocumentId,
    String? liabilityBasis,
    bool? thirdPartyFault,
    bool? forceMajeure,
    String? workerNotifiedAt,
  }) => _perform(
    d.id,
    () => _repository.reviewDiscrepancy(
      id: d.id,
      action: action,
      note: note,
      evidence: evidence,
      attributedStaffId: attributedStaffId,
      deductionAmount: deductionAmount,
      liabilityDocumentId: liabilityDocumentId,
      liabilityBasis: liabilityBasis,
      thirdPartyFault: thirdPartyFault,
      forceMajeure: forceMajeure,
      workerNotifiedAt: workerNotifiedAt,
    ),
  );

  Future<bool> recordArticle91NoticeEvidence(
    HrDiscrepancy discrepancy, {
    required String notifiedAt,
    required String deliveryMethod,
    required String deliveryDocumentId,
  }) => _perform(
    discrepancy.id,
    () => _repository.recordArticle91NoticeEvidence(
      discrepancyId: discrepancy.id,
      notifiedAt: notifiedAt,
      deliveryMethod: deliveryMethod,
      deliveryDocumentId: deliveryDocumentId,
    ),
  );
}
