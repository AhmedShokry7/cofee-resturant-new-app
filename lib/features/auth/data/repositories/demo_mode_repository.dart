import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:new_coffee/core/services/supabase_service.dart';

/// Small client for the existing server-owned customer verification policy
/// and its isolated demo workflow RPC. The database remains authoritative;
/// every write validates the allow-list and policy again on the server.
class DemoModeRepository {
  DemoModeRepository({SupabaseClient? client}) : _providedClient = client;

  final SupabaseClient? _providedClient;

  SupabaseClient? get _client =>
      _providedClient ??
      (SupabaseService.isReady ? SupabaseService.client : null);

  Future<bool> isCurrentCustomerAuthorized() async {
    final client = _client;
    if (client == null) return false;
    try {
      final result = await client.rpc('customer_verification_policy');
      if (result is! Map) return false;
      final policy = Map<String, dynamic>.from(result);
      final version = int.tryParse(policy['version']?.toString() ?? '');
      final mode = policy['mode']?.toString();
      final demo = policy['demo'];
      if (version == null ||
          version < 1 ||
          (mode != 'email_first' && mode != 'sms_enabled') ||
          demo is! Map) {
        return false;
      }
      return demo['enabled'] == true && demo['authorized'] == true;
    } catch (_) {
      // An unavailable or malformed server policy never enables Demo Mode.
      return false;
    }
  }

  Future<Map<String, dynamic>> createWorkflow({
    required String workflowType,
    required Map<String, dynamic> payload,
    required String idempotencyKey,
  }) async {
    if (!const {'checkout', 'reservation', 'event'}.contains(workflowType)) {
      throw ArgumentError.value(workflowType, 'workflowType');
    }
    if (idempotencyKey.trim().isEmpty || idempotencyKey.length > 128) {
      throw ArgumentError.value(idempotencyKey, 'idempotencyKey');
    }
    final client = _client;
    if (client == null) throw StateError('Supabase client unavailable');
    final result = await client.rpc(
      'create_demo_customer_workflow',
      params: {
        'p_workflow_type': workflowType,
        'p_payload': payload,
        'p_idempotency_key': idempotencyKey,
      },
    );
    if (result is! Map) throw StateError('Demo workflow response unavailable');
    final response = Map<String, dynamic>.from(result);
    if (response['demo'] != true ||
        response['status'] != 'simulated' ||
        response['workflow_id'] == null ||
        response['reference'] == null) {
      throw StateError('Demo workflow response invalid');
    }
    return response;
  }
}
