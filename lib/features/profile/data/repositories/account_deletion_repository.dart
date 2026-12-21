import 'package:new_coffee/core/services/supabase_service.dart';

class AccountDeletionRepository {
  const AccountDeletionRepository({
    this.currentUserId,
    this.rpc,
    this.processRequest,
  });

  final String? Function()? currentUserId;
  final Future<dynamic> Function(String name, Map<String, dynamic> params)? rpc;
  final Future<void> Function(String requestId)? processRequest;

  String? get _userId => currentUserId != null
      ? currentUserId!.call()
      : SupabaseService.client.auth.currentUser?.id;
  Future<dynamic> _call(String name) => rpc == null
      ? SupabaseService.client.rpc(name)
      : rpc!(name, const <String, dynamic>{});

  Future<String> requestDeletion() async {
    if (_userId == null) {
      throw StateError('Sign in to delete your account.');
    }
    final id = await _call('request_account_deletion');
    return id.toString();
  }

  /// Claims and completes the customer's own deletion request immediately.
  /// The Edge Function keeps the service role credential on the server.
  Future<void> deleteAccountImmediately() async {
    final requestId = await requestDeletion();
    if (processRequest != null) {
      await processRequest!(requestId);
      return;
    }

    final response = await SupabaseService.client.functions.invoke(
      'process-account-deletion',
      body: {'request_id': requestId},
    );
    final result = response.data;
    if (response.status != 200 ||
        result is! Map ||
        result['status'] != 'completed') {
      throw StateError('account_deletion_not_completed');
    }
  }

  Future<Map<String, dynamic>?> currentRequest() async {
    if (_userId == null) return null;
    final result = await _call('my_account_deletion_request');
    if (result is! Map) return null;
    return Map<String, dynamic>.from(result);
  }
}
