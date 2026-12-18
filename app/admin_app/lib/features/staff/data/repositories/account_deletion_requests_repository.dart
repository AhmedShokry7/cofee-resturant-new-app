import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class AccountDeletionRequestsRepository {
  Future<List<Map<String, dynamic>>> load();

  Future<void> reject(String id);

  Future<void> process(String id);
}

class SupabaseAccountDeletionRequestsRepository
    implements AccountDeletionRequestsRepository {
  const SupabaseAccountDeletionRequestsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> load() async {
    final result = await _client.rpc(
      'admin_list_account_deletion_requests',
      params: {'p_limit': 100},
    );
    return (result as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  @override
  Future<void> reject(String id) async {
    await _client.rpc(
      'admin_reject_account_deletion',
      params: {'p_id': id, 'p_note': 'Reviewed by administration'},
    );
  }

  @override
  Future<void> process(String id) async {
    final result = await _client.functions.invoke(
      'process-account-deletion',
      body: {'request_id': id},
    );
    if (result.status < 200 || result.status >= 300) {
      throw StateError('processing failed');
    }
  }
}
