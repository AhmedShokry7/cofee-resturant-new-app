import 'package:admin_app/core/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    required String provider,
    required String model,
    required String baseUrl,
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
        'p_provider': provider,
        'p_model': model,
        'p_base_url': baseUrl,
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
    final response = await _db.functions.invoke(
      'ai-assistant',
      body: <String, dynamic>{
        'action': 'test_provider_key',
        'channel': channel,
        'provider': provider,
        'model': model,
        'baseUrl': baseUrl,
        if (apiKey != null && apiKey.trim().isNotEmpty) 'apiKey': apiKey.trim(),
      },
    );
    final data = response.data;
    if (response.status < 200 || response.status >= 300 || data is! Map) {
      throw const FormatException('Provider key test failed');
    }
    final result = Map<String, dynamic>.from(data);
    if (result['ok'] != true) {
      throw const FormatException('Provider key test failed');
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
