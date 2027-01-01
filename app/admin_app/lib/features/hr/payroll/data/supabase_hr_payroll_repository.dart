import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/core/services/supabase_service.dart';

import '../domain/hr_payroll_models.dart';
import '../domain/hr_payroll_repository.dart';

class SupabaseHrPayrollRepository implements HrPayrollRepository {
  SupabaseHrPayrollRepository({this._client});
  final SupabaseClient? _client;
  SupabaseClient get client => _client ?? SupabaseService.client;

  @override
  Future<HrJson> exportRun(String id) async =>
      hrJson(
        await client.rpc('admin_hr_payroll_export', params: {'p_run_id': id}),
      ) ??
      {};

  @override
  Future<HrJson> loadWpsReadiness(String id) async =>
      hrJson(
        await client.rpc('admin_hr_wps_readiness', params: {'p_run_id': id}),
      ) ??
      <String, dynamic>{};

  @override
  Future<HrJson> generateWpsFile({
    required String runId,
    required String fileReference,
    required DateTime valueDate,
  }) async =>
      hrJson(
        await client.rpc(
          'admin_hr_wps_generate_file',
          params: {
            'p_run_id': runId,
            'p_file_reference': fileReference,
            'p_value_date':
                '${valueDate.year.toString().padLeft(4, '0')}-${valueDate.month.toString().padLeft(2, '0')}-${valueDate.day.toString().padLeft(2, '0')}',
          },
        ),
      ) ??
      <String, dynamic>{};

  @override
  Future<HrJson?> loadWpsEmployeeProfile(String staffId) async => hrJson(
    await client.rpc(
      'admin_hr_wps_employee_profile',
      params: {'p_staff_id': staffId},
    ),
  );

  @override
  Future<HrJson?> loadWpsEstablishmentProfile() async =>
      hrJson(await client.rpc('admin_hr_wps_establishment_profile'));

  @override
  Future<void> saveWpsEmployeeProfile({
    required String staffId,
    required String bankCode,
    required String bankName,
    required String iban,
    required String legalName,
    required String idKind,
    required String idNumber,
  }) async {
    await client.rpc(
      'admin_hr_wps_save_employee_profile',
      params: {
        'p_staff_id': staffId,
        'p_worker_bank_code': bankCode,
        'p_worker_bank_name': bankName,
        'p_worker_iban': iban,
        'p_worker_legal_name': legalName,
        'p_worker_id_kind': idKind,
        'p_worker_id': idNumber,
      },
    );
  }

  @override
  Future<void> saveWpsEstablishmentProfile({
    required String bankDestinationCode,
    required String establishmentBankId,
    required String molEstablishmentId,
    required String bankIban,
  }) async {
    await client.rpc(
      'admin_hr_wps_save_establishment',
      params: {
        'p_bank_destination_code': bankDestinationCode,
        'p_establishment_bank_id': establishmentBankId,
        'p_mol_establishment_id': molEstablishmentId,
        'p_bank_iban': bankIban,
      },
    );
  }

  @override
  Future<List<HrPayrollRun>> loadRuns() async {
    final raw = await client.rpc(
      'admin_hr_payroll_runs',
      params: {'p_limit': 24},
    );
    return hrJsonList(raw).map(HrPayrollRun.fromJson).toList(growable: false);
  }

  @override
  Future<HrJson> loadRun(
    String id, {
    bool includeAttendanceReview = false,
  }) async {
    final run =
        hrJson(
          await client.rpc('admin_hr_payroll_run', params: {'p_run_id': id}),
        ) ??
        <String, dynamic>{};
    if (!includeAttendanceReview) return run;
    final review = hrJson(
      await client.rpc(
        'admin_hr_payroll_attendance_review_status',
        params: {
          'p_period_year': run['period_year'],
          'p_period_month': run['period_month'],
        },
      ),
    );
    return {...run, 'attendance_review': review};
  }

  @override
  Future<HrPayrollPreview> preview(
    int year,
    int month, {
    bool includeAttendanceData = true,
    bool includeAttendanceReview = true,
  }) async {
    final payroll =
        hrJson(
          await client.rpc(
            'admin_hr_preview_payroll',
            params: {'p_period_year': year, 'p_period_month': month},
          ),
        ) ??
        <String, dynamic>{};
    final attendanceHours = includeAttendanceData
        ? hrJson(
                await client.rpc(
                  'admin_hr_payroll_attendance_hours',
                  params: {'p_period_year': year, 'p_period_month': month},
                ),
              ) ??
              <String, dynamic>{}
        : <String, dynamic>{};
    final attendanceReview = includeAttendanceReview
        ? hrJson(
                await client.rpc(
                  'admin_hr_payroll_attendance_review_status',
                  params: {'p_period_year': year, 'p_period_month': month},
                ),
              ) ??
              <String, dynamic>{}
        : <String, dynamic>{};
    return HrPayrollPreview.fromJson({
      ...payroll,
      'attendance_hours': attendanceHours,
      'attendance_review': attendanceReview,
    });
  }

  @override
  Future<HrJson> recordAttendanceReview(
    int year,
    int month,
    String note,
  ) async =>
      hrJson(
        await client.rpc(
          'admin_hr_record_payroll_attendance_review',
          params: {
            'p_period_year': year,
            'p_period_month': month,
            'p_review_note': note,
          },
        ),
      ) ??
      <String, dynamic>{};

  @override
  Future<void> generate(int year, int month, String? note) async {
    await client.rpc(
      'admin_hr_generate_payroll',
      params: {'p_period_year': year, 'p_period_month': month, 'p_note': note},
    );
  }

  @override
  Future<void> approve(String runId, String? note) async {
    await client.rpc(
      'admin_hr_approve_payroll',
      params: {'p_run_id': runId, 'p_note': note},
    );
  }

  @override
  Future<void> markPaid(String runId, String? reference) async {
    await client.rpc(
      'admin_hr_pay_payroll',
      params: {'p_run_id': runId, 'p_note': reference},
    );
  }

  @override
  Future<void> cancel(String runId, String reason) async {
    await client.rpc(
      'admin_hr_cancel_payroll_run',
      params: {'p_run_id': runId, 'p_note': reason},
    );
  }

  @override
  Future<void> closePeriod(String runId, String? note) async {
    await client.rpc(
      'admin_hr_close_payroll_period',
      params: {'p_run_id': runId, 'p_note': note},
    );
  }

  @override
  Future<void> correction({
    required String statementId,
    required String kind,
    required double amount,
    required String reason,
    DateTime? effectiveDate,
  }) async {
    await client.rpc(
      'admin_hr_payroll_correction',
      params: {
        'p_statement_id': statementId,
        'p_kind': kind,
        'p_amount': amount,
        'p_reason': reason,
        'p_effective_date': effectiveDate == null
            ? null
            : '${effectiveDate.year.toString().padLeft(4, '0')}-${effectiveDate.month.toString().padLeft(2, '0')}-${effectiveDate.day.toString().padLeft(2, '0')}',
      },
    );
  }
}
