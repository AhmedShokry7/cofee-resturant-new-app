import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/core/services/supabase_service.dart';

import '../../domain/models/hr_finance_models.dart';
import '../../domain/repositories/hr_finance_repository.dart';

class SupabaseHrFinanceRepository implements HrFinanceRepository {
  SupabaseHrFinanceRepository({this.clientOverride});
  SupabaseHrFinanceRepository.withClient(this.clientOverride);
  final SupabaseClient? clientOverride;
  SupabaseClient get client => clientOverride ?? SupabaseService.client;

  @override
  Future<List<HrAdvance>> loadAdvances() async => _rows(
    await client.rpc(
      'admin_hr_advances',
      params: {'p_status': null, 'p_staff_id': null, 'p_limit': 100},
    ),
  ).map(HrAdvance.fromJson).toList(growable: false);

  @override
  Future<List<HrAdjustment>> loadAdjustments() async => _rows(
    await client.rpc(
      'admin_hr_adjustments',
      params: {
        'p_status': null,
        'p_staff_id': null,
        'p_source_type': null,
        'p_limit': 100,
      },
    ),
  ).map(HrAdjustment.fromJson).toList(growable: false);

  @override
  Future<List<HrDiscrepancy>> loadDiscrepancies() async => _rows(
    await client.rpc(
      'admin_hr_discrepancies',
      params: {'p_status': null, 'p_branch_id': null, 'p_limit': 100},
    ),
  ).map(HrDiscrepancy.fromJson).toList(growable: false);

  @override
  Future<List<HrFinanceEmployee>> loadEmployees() async => _rows(
    await client.rpc(
      'admin_hr_employees',
      params: {
        'p_search': null,
        'p_branch_id': null,
        'p_status': null,
        'p_department': null,
      },
    ),
  ).map(HrFinanceEmployee.fromJson).toList(growable: false);

  @override
  Future<Map<String, dynamic>> loadOvertimeBasis(
    String staffId,
    String date,
  ) async {
    final raw = await client.rpc(
      'admin_hr_overtime_basis',
      params: {'p_staff_id': staffId, 'p_effective_on': date},
    );
    return raw is Map ? Map<String, dynamic>.from(raw) : const {};
  }

  @override
  Future<Map<String, dynamic>> loadOvertimeAnnualUsage(
    String staffId,
    int year,
  ) async {
    final raw = await client.rpc(
      'admin_hr_overtime_annual_usage',
      params: {'p_staff_id': staffId, 'p_year': year},
    );
    return raw is Map ? Map<String, dynamic>.from(raw) : const {};
  }

  @override
  Future<List<Map<String, dynamic>>> loadOvertimeConsentDocuments(
    String staffId,
    String date,
  ) async {
    final raw = await client.rpc(
      'admin_hr_overtime_consent_documents',
      params: {'p_staff_id': staffId, 'p_effective_date': date},
    );
    if (raw is! List) {
      throw const FormatException('Invalid overtime consent document list');
    }
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> loadOvertimeAssignments(
    String staffId,
    String date,
  ) async {
    final raw = await client.rpc(
      'admin_hr_overtime_assignments',
      params: {'p_staff_id': staffId, 'p_effective_on': date},
    );
    if (raw is! List) {
      throw const FormatException('Invalid overtime assignment list');
    }
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> loadDeductionConsentDocuments(
    String staffId,
  ) async {
    final raw = await client.rpc(
      'admin_hr_deduction_consent_documents',
      params: {'p_staff_id': staffId},
    );
    if (raw is! List) {
      throw const FormatException('Invalid consent document list');
    }
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> loadDamageEvidenceDocuments(
    String staffId,
  ) async {
    final raw = await client.rpc(
      'admin_hr_damage_evidence_documents',
      params: {'p_staff_id': staffId},
    );
    if (raw is! List) {
      throw const FormatException('Invalid damage evidence document list');
    }
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> loadArticle91NoticeDocuments(
    String staffId,
  ) async => _documentRows(
    await client.rpc(
      'admin_hr_article91_notice_documents',
      params: {'p_staff_id': staffId},
    ),
  );

  @override
  Future<void> recordArticle91NoticeEvidence({
    required String discrepancyId,
    required String notifiedAt,
    required String deliveryMethod,
    required String deliveryDocumentId,
  }) async {
    await client.rpc(
      'admin_hr_record_article91_notice',
      params: {
        'p_discrepancy_id': discrepancyId,
        'p_notified_at': notifiedAt,
        'p_delivery_method': deliveryMethod.trim(),
        'p_delivery_document_id': deliveryDocumentId,
      },
    );
  }

  @override
  Future<List<Map<String, dynamic>>> loadCourtJudgmentDocuments(
    String staffId,
  ) async => _documentRows(
    await client.rpc(
      'admin_hr_court_judgment_documents',
      params: {'p_staff_id': staffId},
    ),
  );

  @override
  Future<List<Map<String, dynamic>>> loadRefundPaymentDocuments(
    String staffId,
  ) async => _documentRows(
    await client.rpc(
      'admin_hr_refund_payment_documents',
      params: {'p_staff_id': staffId},
    ),
  );

  @override
  Future<bool> loadCashierDeductionEnabled() async {
    final raw = await client.rpc('admin_hr_reference');
    return raw is Map &&
        raw['settings'] is Map &&
        (raw['settings'] as Map)['cashier_deduction_allowed'] == true;
  }

  @override
  Future<void> reviewAdvance(
    String id,
    bool approve,
    double? installment,
    String? note,
  ) async {
    await client.rpc(
      'admin_hr_review_advance',
      params: {
        'p_advance_id': id,
        'p_approve': approve,
        'p_installment': installment,
        'p_note': note,
      },
    );
  }

  @override
  Future<void> disburseAdvance(String id, String? note) async => client.rpc(
    'admin_hr_disburse_advance',
    params: {'p_advance_id': id, 'p_note': note},
  );

  @override
  Future<void> cancelAdvance(String id, String? note) async => client.rpc(
    'admin_hr_cancel_advance',
    params: {'p_advance_id': id, 'p_note': note},
  );

  @override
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
  }) async {
    if (kind == 'overtime' &&
        (overtimeAssignmentId == null || overtimeAssignmentId.isEmpty)) {
      throw ArgumentError.value(overtimeAssignmentId, 'overtimeAssignmentId');
    }
    await client.rpc(
      kind == 'overtime'
          ? 'admin_hr_create_overtime_adjustment_from_assignment'
          : 'admin_hr_create_adjustment_with_consent',
      params: {
        if (kind != 'overtime') 'p_staff_id': staffId,
        if (kind != 'overtime') 'p_kind': kind,
        'p_amount': amount,
        'p_reason': reason,
        if (kind != 'overtime') 'p_effective_date': date,
        if (kind == 'overtime') 'p_hours': quantity,
        if (kind == 'overtime') 'p_assignment_id': overtimeAssignmentId,
        if (kind != 'overtime') 'p_quantity': quantity,
        'p_consent_document_id': consentDocumentId,
        if (kind == 'overtime')
          'p_overtime_worker_consent_event_id': overtimeWorkerConsentEventId,
      },
    );
  }

  @override
  Future<void> reviewAdjustment(String id, bool approve, String? note) async =>
      client.rpc(
        'admin_hr_review_adjustment',
        params: {'p_adjustment_id': id, 'p_approve': approve, 'p_note': note},
      );

  @override
  Future<void> reverseAdjustment(String id, String reason) async => client.rpc(
    'admin_hr_reverse_adjustment',
    params: {'p_adjustment_id': id, 'p_reason': reason},
  );

  @override
  Future<void> reviewDamageDeductionAppeal(String appealId, String note) async {
    await client.rpc(
      'admin_hr_review_damage_deduction_appeal',
      params: {'p_appeal_id': appealId, 'p_note': note},
    );
  }

  @override
  Future<void> recordDamageCourtJudgment({
    required String adjustmentId,
    required String judgmentDate,
    required double employerAwardAmount,
    required String judgmentDocumentId,
    required String note,
  }) async {
    await client.rpc(
      'admin_hr_record_damage_court_judgment',
      params: {
        'p_adjustment_id': adjustmentId,
        'p_judgment_date': judgmentDate,
        'p_employer_award_amount': employerAwardAmount,
        'p_judgment_document_id': judgmentDocumentId,
        'p_note': note.trim(),
      },
    );
  }

  @override
  Future<void> recordDamageRefundPayment({
    required String judgmentId,
    required double amount,
    required String paidOn,
    required String paymentDocumentId,
    required String note,
  }) async {
    await client.rpc(
      'admin_hr_record_damage_refund_payment',
      params: {
        'p_judgment_id': judgmentId,
        'p_amount': amount,
        'p_paid_on': paidOn,
        'p_payment_document_id': paymentDocumentId,
        'p_note': note.trim(),
      },
    );
  }

  @override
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
  }) async {
    await client.rpc(
      action == 'deduct'
          ? 'admin_hr_review_discrepancy_article91'
          : 'admin_hr_review_discrepancy',
      params: action == 'deduct'
          ? {
              'p_discrepancy_id': id,
              'p_note': note,
              'p_evidence': evidence,
              'p_deduction_amount': deductionAmount,
              'p_liability_document_id': liabilityDocumentId,
              'p_liability_basis': liabilityBasis,
              'p_third_party_fault': thirdPartyFault,
              'p_force_majeure': forceMajeure,
              'p_worker_notified_at': workerNotifiedAt,
            }
          : {
              'p_discrepancy_id': id,
              'p_action': action,
              'p_note': note,
              'p_evidence': evidence,
              'p_attributed_staff': attributedStaffId,
              'p_deduction_amount': deductionAmount,
            },
    );
  }

  List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList(growable: false)
      : const [];

  List<Map<String, dynamic>> _documentRows(Object? value) {
    if (value is! List) {
      throw const FormatException('Invalid HR document list');
    }
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }
}
