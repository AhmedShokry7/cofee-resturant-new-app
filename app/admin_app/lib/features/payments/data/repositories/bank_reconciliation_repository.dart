import 'package:admin_app/core/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BankReconciliationRepository {
  BankReconciliationRepository({SupabaseClient? client})
    : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  Future<Map<String, dynamic>> importStatement({
    required String accountKey,
    required String fileName,
    required String sha256,
    required List<Map<String, Object?>> rows,
  }) async {
    final value = await _client.rpc(
      'admin_import_bank_statement',
      params: {
        'p_bank_account_key': accountKey.trim(),
        'p_source_file_name': fileName,
        'p_content_sha256': sha256,
        'p_lines': rows,
      },
    );
    if (value is! Map) {
      throw StateError('Invalid bank statement import response');
    }
    return Map<String, dynamic>.from(value);
  }

  Future<Map<String, dynamic>> loadReport({
    DateTime? from,
    DateTime? toExclusive,
    String? branchId,
    int limit = 100,
    int offset = 0,
  }) async {
    final value = await _client.rpc(
      'admin_bank_reconciliation_report',
      params: {
        'p_from': from?.toUtc().toIso8601String(),
        'p_to': toExclusive?.toUtc().toIso8601String(),
        'p_branch_id': branchId,
        'p_limit': limit,
        'p_offset': offset,
      },
    );
    if (value is! Map) throw StateError('Invalid bank reconciliation report');
    return Map<String, dynamic>.from(value);
  }

  Future<List<Map<String, dynamic>>> loadCandidates(String bankLineId) async {
    final value = await _client.rpc(
      'admin_bank_reconciliation_candidates',
      params: {'p_bank_line_id': bankLineId},
    );
    if (value is! List) throw StateError('Invalid settlement candidates');
    return [
      for (final row in value)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }

  Future<Map<String, dynamic>> proposeMatch({
    required String bankLineId,
    required int expectedVersion,
    required List<Map<String, Object?>> allocations,
    required String reason,
  }) async {
    final value = await _client.rpc(
      'admin_propose_bank_match',
      params: {
        'p_bank_line_id': bankLineId,
        'p_expected_version': expectedVersion,
        'p_allocations': allocations,
        'p_reason': reason.trim(),
      },
    );
    if (value is! Map) throw StateError('Invalid bank match response');
    return Map<String, dynamic>.from(value);
  }

  Future<Map<String, dynamic>> reviewMatch({
    required String matchId,
    required bool approve,
    required String reason,
  }) async {
    final value = await _client.rpc(
      'admin_review_bank_match',
      params: {
        'p_match_id': matchId,
        'p_approve': approve,
        'p_reason': reason.trim(),
      },
    );
    if (value is! Map) throw StateError('Invalid bank review response');
    return Map<String, dynamic>.from(value);
  }

  Future<void> markDiscrepancy({
    required String bankLineId,
    required int expectedVersion,
    required String reason,
  }) async {
    await _client.rpc(
      'admin_mark_bank_discrepancy',
      params: {
        'p_bank_line_id': bankLineId,
        'p_expected_version': expectedVersion,
        'p_reason': reason.trim(),
      },
    );
  }

  Future<List<Map<String, dynamic>>> loadAudit(String bankLineId) async {
    final value = await _client.rpc(
      'admin_bank_reconciliation_audit',
      params: {'p_bank_line_id': bankLineId},
    );
    if (value is! List) throw StateError('Invalid reconciliation audit');
    return [
      for (final row in value)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }
}
