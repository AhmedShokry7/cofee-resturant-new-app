import 'package:admin_app/core/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Raised when the provider key test fails; [code] names the cause, such as
/// `provider_rejected_key` or `provider_unavailable`.
class AiProviderKeyTestException implements Exception {
  const AiProviderKeyTestException(this.code);

  final String code;
}

/// Counts only the task traces retained in the caller's 30 latest conversations.
/// The conversation RPC enforces staff ownership before returning any rows.
class AiActivitySummary {
  const AiActivitySummary({
    required this.conversations,
    required this.completed,
    required this.partial,
    required this.blocked,
    required this.pending,
    required this.toolSteps,
    required this.failedSteps,
    this.serverRuns,
    this.serverCompleted,
    this.serverPartial,
    this.serverBlocked,
    this.serverPending,
    this.serverRunning,
    this.serverCancelled,
    this.serverSteps,
    this.serverFailedSteps,
  });

  final int conversations;
  final int completed;
  final int partial;
  final int blocked;
  final int pending;
  final int toolSteps;
  final int failedSteps;
  final int? serverRuns;
  final int? serverCompleted;
  final int? serverPartial;
  final int? serverBlocked;
  final int? serverPending;
  final int? serverRunning;
  final int? serverCancelled;
  final int? serverSteps;
  final int? serverFailedSteps;

  static AiActivitySummary fromConversations(
    List<dynamic> rows, {
    Map<String, dynamic>? serverSummary,
  }) {
    var completed = 0;
    var partial = 0;
    var blocked = 0;
    var pending = 0;
    var steps = 0;
    var failed = 0;
    for (final row in rows) {
      if (row is! Map || row['messages'] is! List) continue;
      for (final message in row['messages'] as List) {
        if (message is! Map || message['role'] != 'assistant') continue;
        final task = message['task'];
        if (task is! Map) continue;
        switch (task['state']) {
          case 'completed':
            completed++;
          case 'partially_completed':
            partial++;
          case 'blocked':
            blocked++;
          case 'pending_confirmation':
            pending++;
        }
        final executions = task['executions'];
        if (executions is! List) continue;
        for (final execution in executions) {
          if (execution is! Map || execution['ok'] is! bool) continue;
          steps++;
          if (execution['ok'] == false) failed++;
        }
      }
    }
    return AiActivitySummary(
      conversations: rows.length,
      completed: completed,
      partial: partial,
      blocked: blocked,
      pending: pending,
      toolSteps: steps,
      failedSteps: failed,
      serverRuns: _serverCount(serverSummary, 'runs'),
      serverCompleted: _serverCount(serverSummary, 'completed'),
      serverPartial: _serverCount(serverSummary, 'partial'),
      serverBlocked: _serverCount(serverSummary, 'blocked'),
      serverPending: _serverCount(serverSummary, 'pending'),
      serverRunning: _serverCount(serverSummary, 'running'),
      serverCancelled: _serverCount(serverSummary, 'cancelled'),
      serverSteps: _serverCount(serverSummary, 'steps'),
      serverFailedSteps: _serverCount(serverSummary, 'failed_steps'),
    );
  }

  static int? _serverCount(Map<String, dynamic>? summary, String key) {
    if (summary?['provenance'] != 'server_agent_task_execution') return null;
    final value = summary?[key];
    return value is int && value >= 0 ? value : null;
  }
}

/// Admin-only RPC boundary for assistant configuration and shop knowledge.
/// Provider credentials are write-only: the database returns a configured
/// flag, never the secret itself.
class AiKnowledgeRepository {
  AiKnowledgeRepository([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;
  SupabaseClient get _db => _client ?? SupabaseService.client;

  Future<Map<String, dynamic>> loadConfig() async {
    final raw = await _db.rpc('admin_ai_assistant_config');
    if (raw is! Map) throw const FormatException('Invalid assistant config');
    return Map<String, dynamic>.from(raw);
  }

  Future<List<Map<String, dynamic>>> loadUsage({int days = 30}) async {
    final raw = await _db.rpc(
      'admin_ai_assistant_usage',
      params: <String, dynamic>{'p_days': days},
    );
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  /// Durable, content-free provider status and the latest actor-attributed
  /// policy acknowledgments. The RPC enforces settings.write server-side.
  Future<Map<String, dynamic>> loadProviderControlStatus() async {
    final raw = await _db.rpc('admin_ai_provider_control_status');
    if (raw is! Map) {
      throw const FormatException('Invalid provider control status');
    }
    return Map<String, dynamic>.from(raw);
  }

  Future<void> recordProviderPolicyAcknowledgment({
    required String provider,
    required String model,
    required String policyVersion,
    required String termsUrl,
    required String dataClassification,
    required bool acknowledged,
  }) async {
    await _db.rpc(
      'admin_ai_record_provider_policy_acknowledgment',
      params: <String, dynamic>{
        'p_provider': provider,
        'p_model': model,
        'p_policy_version': policyVersion,
        'p_terms_url': termsUrl,
        'p_data_classification': dataClassification,
        'p_acknowledged': acknowledged,
      },
    );
  }

  Future<AiActivitySummary> loadActivitySummary() async {
    final raw = await _db.rpc('admin_ai_conversations_list');
    if (raw is! List) throw const FormatException('Invalid conversation list');
    Map<String, dynamic>? serverSummary;
    try {
      final summary = await _db.rpc(
        'admin_ai_agent_task_activity_summary',
        params: const <String, dynamic>{'p_conversation_limit': 30},
      );
      if (summary is Map) {
        serverSummary = Map<String, dynamic>.from(summary);
      }
    } catch (_) {
      // Client-reported conversation activity remains available if the
      // additive server checkpoint migration has not been installed.
    }
    return AiActivitySummary.fromConversations(
      raw,
      serverSummary: serverSummary,
    );
  }

  Future<Map<String, dynamic>> loadCapabilities() async {
    final FunctionResponse response = await _db.functions.invoke(
      'ai-assistant',
      body: const <String, dynamic>{'action': 'list_admin_capabilities'},
    );
    if (response.status < 200 ||
        response.status >= 300 ||
        response.data is! Map) {
      throw const FormatException('Assistant capabilities unavailable');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> loadEvaluationCases() async {
    final FunctionResponse response = await _db.functions.invoke(
      'ai-assistant',
      body: const <String, dynamic>{'action': 'list_admin_evaluation_cases'},
    );
    if (response.status < 200 ||
        response.status >= 300 ||
        response.data is! Map) {
      throw const FormatException('Assistant evaluation fixtures unavailable');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> validateEvaluationCase(String caseId) async {
    final FunctionResponse response = await _db.functions.invoke(
      'ai-assistant',
      body: <String, dynamic>{
        'action': 'validate_admin_evaluation_case',
        'caseId': caseId,
      },
    );
    if (response.status < 200 ||
        response.status >= 300 ||
        response.data is! Map) {
      throw const FormatException('Evaluation fixture validation failed');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> loadArticles({
    String? search,
    int limit = 200,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_knowledge_articles',
      params: <String, dynamic>{'p_search': search, 'p_limit': limit},
    );
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  Future<void> saveConfig({
    required String customerProvider,
    required String customerModel,
    required String customerBaseUrl,
    required String adminProvider,
    required String adminModel,
    required String adminBaseUrl,
    required String systemPrompt,
    required String tone,
    required int maxReplyChars,
    required String fallbackReply,
    required bool enabled,
    String? customerApiKey,
    String? adminApiKey,
    required bool useCustomerKey,
    required bool useAdminKey,
  }) async {
    await _db.rpc(
      'admin_ai_assistant_save_config',
      params: <String, dynamic>{
        // Keep the legacy fields aligned with the customer channel for older
        // Edge Function deployments while each channel has its own settings.
        'p_provider': customerProvider,
        'p_model': customerModel,
        'p_base_url': customerBaseUrl,
        'p_customer_provider': customerProvider,
        'p_customer_model': customerModel,
        'p_customer_base_url': customerBaseUrl,
        'p_admin_provider': adminProvider,
        'p_admin_model': adminModel,
        'p_admin_base_url': adminBaseUrl,
        'p_system_prompt': systemPrompt,
        'p_tone': tone,
        'p_max_reply_chars': maxReplyChars,
        'p_fallback_reply': fallbackReply,
        'p_enabled': enabled,
        'p_customer_api_key': customerApiKey,
        'p_admin_api_key': adminApiKey,
        'p_use_customer_key': useCustomerKey,
        'p_use_admin_key': useAdminKey,
      },
    );
  }

  Future<Map<String, dynamic>> testProviderKey({
    required String channel,
    required String provider,
    required String model,
    required String baseUrl,
    String? apiKey,
  }) async {
    return _invokeProviderTest(<String, dynamic>{
      'action': 'test_provider_key',
      'channel': channel,
      'provider': provider,
      'model': model,
      'baseUrl': baseUrl,
      if (apiKey != null && apiKey.trim().isNotEmpty) 'apiKey': apiKey.trim(),
    });
  }

  Future<Map<String, dynamic>> testAdminToolCalling({
    required String provider,
    required String model,
    required String baseUrl,
    String? apiKey,
  }) => _invokeProviderTest(<String, dynamic>{
    'action': 'test_admin_tool_calling',
    'channel': 'admin',
    'provider': provider,
    'model': model,
    'baseUrl': baseUrl,
    if (apiKey != null && apiKey.trim().isNotEmpty) 'apiKey': apiKey.trim(),
  });

  Future<Map<String, dynamic>> _invokeProviderTest(
    Map<String, dynamic> body,
  ) async {
    final FunctionResponse response;
    try {
      response = await _db.functions.invoke('ai-assistant', body: body);
    } on FunctionException catch (error) {
      final details = error.details;
      final code = details is Map ? details['error'] : null;
      throw AiProviderKeyTestException(
        code is String ? code : 'provider_test_unknown',
      );
    }
    final data = response.data;
    if (response.status < 200 || response.status >= 300 || data is! Map) {
      throw const AiProviderKeyTestException('provider_test_unknown');
    }
    final result = Map<String, dynamic>.from(data);
    if (result['ok'] != true) {
      throw AiProviderKeyTestException(
        result['error'] is String
            ? result['error'] as String
            : 'provider_test_unknown',
      );
    }
    return result;
  }

  Future<void> saveArticle(Map<String, dynamic> article) async {
    await _db.rpc(
      'admin_ai_knowledge_save_article',
      params: <String, dynamic>{'p_article': article},
    );
  }

  Future<void> deleteArticle(String id) async {
    await _db.rpc(
      'admin_ai_knowledge_delete_article',
      params: <String, dynamic>{'p_id': id},
    );
  }

  Future<List<Map<String, dynamic>>> loadReplyExamples() async {
    final raw = await _db.rpc('admin_ai_reply_examples');
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  Future<void> saveReplyExample(Map<String, dynamic> example) async {
    await _db.rpc(
      'admin_ai_reply_example_save',
      params: <String, dynamic>{'p_example': example},
    );
  }

  Future<void> deleteReplyExample(String id) async {
    await _db.rpc(
      'admin_ai_reply_example_delete',
      params: <String, dynamic>{'p_id': id},
    );
  }
}
