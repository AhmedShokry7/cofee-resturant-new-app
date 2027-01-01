import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/config/app_config.dart';
import 'package:admin_app/core/services/supabase_service.dart';

/// Read/write adapter for the finance RPCs exposed to the Admin dashboard.
class TaxInvoiceRepository {
  TaxInvoiceRepository([this._client]);

  final SupabaseClient? _client;
  SupabaseClient get _supabase => _client ?? SupabaseService.client;

  Future<List<Map<String, dynamic>>> loadZatcaWorkspace({
    String? branchId,
  }) async {
    final value = await _supabase.rpc(
      'admin_zatca_workspace',
      params: {'p_branch_id': branchId},
    );
    final branches = (value is Map ? value['branches'] : null);
    return branches is List
        ? branches
              .whereType<Map>()
              .map((x) => Map<String, dynamic>.from(x))
              .toList(growable: false)
        : const [];
  }

  Future<void> saveZatcaBranchProfile({
    required String branchId,
    required String commercialRegistration,
    required Map<String, dynamic> nationalAddress,
    required String businessActivity,
  }) async {
    await _supabase.rpc(
      'admin_zatca_save_branch_profile',
      params: {
        'p_branch_id': branchId,
        'p_commercial_registration': commercialRegistration,
        'p_national_address': nationalAddress,
        'p_business_activity': businessActivity,
      },
    );
  }

  Future<String> registerZatcaUnit({
    required String branchId,
    required String environment,
    required String commonName,
    required String serialNumber,
    required String organizationUnit,
    required String businessActivity,
  }) async {
    final result = await _supabase.rpc(
      'admin_zatca_register_unit',
      params: {
        'p_branch_id': branchId,
        'p_environment': environment,
        'p_common_name': commonName,
        'p_serial_number': serialNumber,
        'p_organization_unit': organizationUnit,
        'p_business_activity': businessActivity,
        'p_invoice_type': '1100',
      },
    );
    if (result is! String || result.isEmpty) {
      throw StateError('zatca_unit_not_registered');
    }
    return result;
  }

  Future<Map<String, dynamic>> onboardZatcaUnit({
    required String unitId,
    required String environment,
    required String otp,
    bool renew = false,
    String? productionConfirmation,
  }) async {
    final result = await _supabase.functions.invoke(
      'zatca-onboard',
      body: {
        'unit_id': unitId,
        'environment': environment,
        'otp': otp,
        'renew': renew,
        'production_confirmation': productionConfirmation,
      },
    );
    if (result.status < 200 || result.status >= 300) {
      throw StateError(
        result.data is Map
            ? result.data['error']?.toString() ?? 'zatca_onboarding_failed'
            : 'zatca_onboarding_failed',
      );
    }
    return result.data is Map
        ? Map<String, dynamic>.from(result.data)
        : const {};
  }

  Future<void> retryZatcaDocument(String id) async {
    await _supabase.rpc('admin_zatca_retry', params: {'p_job_id': id});
  }

  Future<Map<String, dynamic>> loadSubscriptionFiscalWorkspace(
    String branchId,
  ) async {
    final value = await _supabase.rpc(
      'admin_subscription_fiscal_workspace',
      params: {'p_branch_id': branchId},
    );
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  Future<void> saveSubscriptionTaxPolicy({
    required String planId,
    required String branchId,
    required String environment,
    required String eventKind,
    required String categoryCode,
    required double rate,
    String? reasonCode,
    String? reasonText,
    required bool taxIncluded,
  }) async {
    await _supabase.rpc(
      'admin_save_subscription_tax_policy',
      params: {
        'p_plan_id': planId,
        'p_branch_id': branchId,
        'p_environment': environment,
        'p_event_kind': eventKind,
        'p_category_code': categoryCode,
        'p_rate': rate,
        'p_reason_code': reasonCode,
        'p_reason_text': reasonText,
        'p_tax_included': taxIncluded,
      },
    );
  }

  Future<void> approveSubscriptionTaxPolicy({
    required String policyId,
    required String advisorApprovalReference,
  }) async {
    await _supabase.rpc(
      'admin_approve_subscription_tax_policy',
      params: {
        'p_policy_id': policyId,
        'p_advisor_approval_reference': advisorApprovalReference,
      },
    );
  }

  Future<void> retrySubscriptionFiscalEvent(String eventId) async {
    await _supabase.rpc(
      'admin_retry_subscription_fiscal_event',
      params: {'p_event_id': eventId},
    );
  }

  Future<Map<String, dynamic>> zatcaDocument({
    required String jobId,
    required String variant,
  }) async {
    final value = await _supabase.rpc(
      'admin_zatca_document',
      params: {'p_job_id': jobId, 'p_variant': variant},
    );
    if (value is! Map || value['xml'] is! String) {
      throw StateError('zatca_document_unavailable');
    }
    return Map<String, dynamic>.from(value);
  }

  Future<void> bindZatcaDevice({
    required String unitId,
    required String reference,
    required String label,
  }) async {
    await _supabase.rpc(
      'admin_zatca_bind_device',
      params: {'p_unit_id': unitId, 'p_reference': reference, 'p_label': label},
    );
  }

  Future<void> setDefaultZatcaUnit(String unitId) async {
    await _supabase.rpc(
      'admin_zatca_set_default_unit',
      params: {'p_unit_id': unitId},
    );
  }

  Future<void> markZatcaUnitRevoked({
    required String unitId,
    required String reason,
  }) async {
    await _supabase.rpc(
      'admin_zatca_mark_unit_revoked',
      params: {
        'p_unit_id': unitId,
        'p_confirmation': 'REVOKED IN FATOORA',
        'p_reason': reason,
      },
    );
  }

  Future<Map<String, dynamic>> issueZatcaDebitNote({
    required String invoiceId,
    required double amount,
    required double vatAmount,
    required String reason,
  }) async {
    final value = await _supabase.rpc(
      'admin_issue_debit_note',
      params: {
        'p_invoice_id': invoiceId,
        'p_amount': amount,
        'p_vat_amount': vatAmount,
        'p_reason': reason.trim(),
      },
    );
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  Future<String?> signedZatcaDocument(
    String documentId, {
    bool adjustment = false,
  }) async {
    if (documentId.trim().isEmpty) return null;
    final response = await _supabase.functions.invoke(
      'invoice-documents',
      body: adjustment
          ? {'adjustment_id': documentId}
          : {'invoice_id': documentId},
    );
    if (response.data is! Map || response.data['status'] != 'ready') {
      return null;
    }
    final uri = Uri.tryParse(response.data['signed_url']?.toString() ?? '');
    final project = Uri.tryParse(AppConfig.supabaseUrl);
    if (uri == null ||
        project == null ||
        uri.scheme != 'https' ||
        uri.host != project.host) {
      return null;
    }
    return uri.toString();
  }

  Future<Map<String, dynamic>> loadConfiguration() async {
    final value = await _supabase.rpc('admin_tax_configuration');
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  /// Loads the effective dated product classifications from the protected
  /// Admin RPC. The RPC remains the permission boundary for branch and role
  /// checks; this repository does not read the underlying table directly.
  Future<Map<String, dynamic>> loadProductTaxWorkspace() async {
    final value = await _supabase.rpc('admin_product_tax_workspace');
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  Future<Map<String, dynamic>> previewProductTaxAssignment({
    required List<String> productIds,
    required String categoryCode,
    required double rate,
    String? reasonCode,
    String? reasonText,
    required DateTime effectiveAt,
  }) async {
    final value = await _supabase.rpc(
      'admin_preview_product_tax_assignment',
      params: {
        'p_product_ids': productIds,
        'p_category_code': categoryCode,
        'p_rate': rate,
        'p_reason_code': reasonCode,
        'p_reason_text': reasonText,
        'p_effective_at': effectiveAt.toUtc().toIso8601String(),
      },
    );
    if (value is! Map) throw StateError('tax_assignment_preview_unavailable');
    return Map<String, dynamic>.from(value);
  }

  Future<int> confirmProductTaxAssignment({
    required List<String> productIds,
    required String categoryCode,
    required double rate,
    String? reasonCode,
    String? reasonText,
    required DateTime effectiveAt,
    required String previewSha256,
  }) async {
    final value = await _supabase.rpc(
      'admin_confirm_product_tax_assignment',
      params: {
        'p_product_ids': productIds,
        'p_category_code': categoryCode,
        'p_rate': rate,
        'p_reason_code': reasonCode,
        'p_reason_text': reasonText,
        'p_effective_at': effectiveAt.toUtc().toIso8601String(),
        'p_preview_sha256': previewSha256,
      },
    );
    if (value is! num) throw StateError('tax_assignment_not_confirmed');
    return value.toInt();
  }

  Future<void> saveConfiguration({
    required String registrationStatus,
    required double taxRate,
    required bool taxIncluded,
    required bool deliveryFeeTaxable,
  }) async {
    await _supabase.rpc(
      'admin_save_tax_configuration',
      params: {
        'p_registration_status': registrationStatus,
        'p_tax_rate': taxRate,
        'p_tax_included': taxIncluded,
        'p_delivery_fee_taxable': deliveryFeeTaxable,
      },
    );
  }

  Future<List<Map<String, dynamic>>> loadInvoices({
    required DateTime from,
    required DateTime until,
    String? branchId,
    String? search,
  }) async {
    final value = await _supabase.rpc(
      'admin_invoice_history',
      params: {
        'p_from': from.toUtc().toIso8601String(),
        'p_until': until.toUtc().toIso8601String(),
        'p_branch_id': branchId,
        'p_search': search,
      },
    );
    return value is List
        ? value
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
        : const [];
  }

  Future<Map<String, dynamic>> loadTaxReport({
    required DateTime from,
    required DateTime until,
    String? branchId,
  }) async {
    final value = await _supabase.rpc(
      'admin_tax_report',
      params: {
        'p_from': from.toUtc().toIso8601String(),
        'p_until': until.toUtc().toIso8601String(),
        'p_branch_id': branchId,
      },
    );
    final report = value is Map
        ? Map<String, dynamic>.from(value)
        : <String, dynamic>{};
    final reconciliation = await _supabase.rpc(
      'admin_financial_reconciliation',
      params: {
        'p_from': from.toUtc().toIso8601String(),
        'p_until': until.toUtc().toIso8601String(),
        'p_branch_id': branchId,
      },
    );
    report['reconciliation'] = reconciliation is Map
        ? Map<String, dynamic>.from(reconciliation)
        : const <String, dynamic>{};
    return report;
  }

  Future<Map<String, dynamic>> loadInvoiceDetail(String orderId) async {
    final value = await _supabase.rpc(
      'admin_order_invoice',
      params: {'p_order_id': orderId},
    );
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  /// Obtains a short-lived URL only after the Edge Function rechecks the
  /// caller's staff role, orders.read permission, and branch scope.
  Future<String?> signedInvoiceDocument(String invoiceId) async {
    if (invoiceId.trim().isEmpty) return null;
    final response = await _supabase.functions.invoke(
      'invoice-documents',
      body: {'invoice_id': invoiceId},
    );
    if (response.data is! Map || response.data['status'] != 'ready') {
      return null;
    }
    final url = response.data['signed_url']?.toString();
    final uri = url == null ? null : Uri.tryParse(url);
    final project = Uri.tryParse(AppConfig.supabaseUrl);
    if (uri == null ||
        project == null ||
        uri.scheme != 'https' ||
        uri.host != project.host) {
      return null;
    }
    return uri.toString();
  }

  /// Secure short-lived URL for the immutable signed/cleared ZATCA XML.
  /// The same server-side authorization and branch checks apply as for PDF.
  Future<String?> signedInvoiceXmlDocument(String invoiceId) async {
    if (invoiceId.trim().isEmpty) return null;
    final response = await _supabase.functions.invoke(
      'invoice-documents',
      body: {'invoice_id': invoiceId},
    );
    if (response.data is! Map || response.data['status'] != 'ready') {
      return null;
    }
    final uri = Uri.tryParse(response.data['xml_signed_url']?.toString() ?? '');
    final project = Uri.tryParse(AppConfig.supabaseUrl);
    if (uri == null ||
        project == null ||
        uri.scheme != 'https' ||
        uri.host != project.host) {
      return null;
    }
    return uri.toString();
  }

  Future<List<Map<String, dynamic>>> loadBranches() async {
    final value = await _supabase.rpc('admin_branches');
    return value is List
        ? value
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
        : const [];
  }
}
