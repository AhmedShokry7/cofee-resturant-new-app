import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/core/config/app_config.dart';
import 'package:admin_app/features/ai_knowledge/domain/entities/ai_knowledge_version.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Admin-only versioned training API. Drafts are isolated from the shared
/// customer knowledge corpus; a reviewed version is searchable only through
/// the authenticated admin RPC until the admin assistant explicitly uses it.
class AiKnowledgeTrainingRepository {
  AiKnowledgeTrainingRepository([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;
  SupabaseClient get _db => _client ?? SupabaseService.client;

  Future<List<AiKnowledgeVersion>> loadVersions({
    String? knowledgeKey,
    AiKnowledgeVersionStatus? status,
    int limit = 100,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_knowledge_version_list',
      params: <String, dynamic>{
        'p_knowledge_key': _blankToNull(knowledgeKey),
        'p_status': status?.value,
        'p_limit': limit.clamp(1, 200).toInt(),
      },
    );
    return _rows(raw).map(AiKnowledgeVersion.fromJson).toList(growable: false);
  }

  Future<AiKnowledgeVersion> loadVersion(String id) async {
    final raw = await _db.rpc(
      'admin_ai_knowledge_version_get',
      params: <String, dynamic>{'p_version_id': id},
    );
    return AiKnowledgeVersion.fromJson(_map(raw));
  }

  Future<AiKnowledgeVersion> saveDraft({
    required String knowledgeKey,
    required AiKnowledgeTrainingKind kind,
    required Map<String, dynamic> payload,
    String? versionId,
    DateTime? expectedUpdatedAt,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_knowledge_version_save_draft',
      params: <String, dynamic>{
        'p_knowledge_key': knowledgeKey.trim(),
        'p_kind': kind.value,
        'p_payload': payload,
        'p_version_id': _blankToNull(versionId),
        'p_expected_updated_at': expectedUpdatedAt?.toUtc().toIso8601String(),
      },
    );
    return AiKnowledgeVersion.fromJson(_map(raw));
  }

  Future<AiKnowledgeVersion> submitForReview(AiKnowledgeVersion version) =>
      _transition(version, 'submit');

  Future<AiKnowledgeVersion> approve(AiKnowledgeVersion version) =>
      _transition(version, 'approve');

  Future<AiKnowledgeVersion> publish(AiKnowledgeVersion version) =>
      _transition(version, 'publish');

  Future<AiKnowledgeVersion> archive(
    AiKnowledgeVersion version, {
    String? reason,
  }) => _transition(version, 'archive', reason: reason);

  /// Creates a new draft copied from a published/archived revision. Existing
  /// history remains immutable and the restored content must be reviewed again.
  Future<AiKnowledgeVersion> rollbackToDraft(
    AiKnowledgeVersion version, {
    String? reason,
  }) => _transition(version, 'rollback', reason: reason);

  Future<List<AiKnowledgeVersionEvent>> loadHistory(String knowledgeKey) async {
    final raw = await _db.rpc(
      'admin_ai_knowledge_version_history',
      params: <String, dynamic>{'p_knowledge_key': knowledgeKey.trim()},
    );
    return _rows(raw)
        .map(AiKnowledgeVersionEvent.fromJson)
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> searchPublished(
    String query, {
    int limit = 6,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_knowledge_search_published',
      params: <String, dynamic>{
        'p_query': query.trim(),
        'p_limit': limit.clamp(1, 12).toInt(),
      },
    );
    return _rows(raw);
  }

  /// Counts operational examples only. The RPC counts stored versions by
  /// lifecycle state; these figures are never inferred from the current page.
  Future<Map<String, dynamic>> loadOperationalLearningStats() async {
    final raw = await _db.rpc('admin_ai_operational_learning_stats');
    return _map(raw);
  }

  /// Reads the separately normalized capability-derived learning corpus.
  Future<Map<String, dynamic>> loadCorpusStats() async {
    final raw = await _db.rpc('admin_ai_learning_corpus_stats');
    return _map(raw);
  }

  /// Returns scheduler state and capacity measured by PostgreSQL. It never
  /// reads Vault values or infers progress from local candidate files.
  Future<Map<String, dynamic>> loadSchedulerStatus() async {
    final raw = await _db.rpc('admin_ai_learning_scheduler_status');
    return _map(raw);
  }

  /// Enables or disables the server-side minute dispatcher. The client sends
  /// only the configured public project URL and publishable key; the server
  /// creates and stores its internal dispatcher credential in Vault.
  Future<Map<String, dynamic>> setLearningSchedulerEnabled(bool enabled) async {
    if (enabled && !AppConfig.isSupabaseConfigured) {
      throw StateError('Public Supabase configuration is unavailable');
    }
    final raw = await _db.rpc(
      'admin_ai_learning_scheduler_set_enabled',
      params: <String, dynamic>{
        'p_enabled': enabled,
        'p_project_url': enabled ? AppConfig.supabaseUrl : null,
        'p_publishable_key': enabled ? AppConfig.supabasePublishableKey : null,
      },
    );
    return _map(raw);
  }

  Future<Map<String, dynamic>> setLearningSchedulerLimits({
    required int maxDatabaseBytes,
    required int maxBatchesPerDispatch,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_learning_scheduler_set_limits',
      params: <String, dynamic>{
        'p_max_database_bytes': maxDatabaseBytes,
        'p_max_batches_per_dispatch': maxBatchesPerDispatch,
      },
    );
    return _map(raw);
  }

  Future<List<Map<String, dynamic>>> loadCorpusUtterances({
    String? afterId,
    String? status,
    String? domain,
    String? dialect,
    String? query,
    int limit = 50,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_learning_utterance_page',
      params: <String, dynamic>{
        'p_after_id': _blankToNull(afterId),
        'p_status': _blankToNull(status),
        'p_domain': _blankToNull(domain),
        'p_dialect': _blankToNull(dialect),
        'p_query': _blankToNull(query),
        'p_limit': limit.clamp(1, 100).toInt(),
      },
    );
    return _rows(raw);
  }

  Future<List<Map<String, dynamic>>> loadGenerationJobs({
    int limit = 50,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_learning_generation_job_list',
      params: <String, dynamic>{'p_limit': limit.clamp(1, 100).toInt()},
    );
    return _rows(raw);
  }

  Future<String> createCapabilityGenerationJob() async {
    final raw = await _db.rpc(
      'admin_ai_learning_generation_job_create',
      params: <String, dynamic>{
        'p_dataset_version': 'admin-ai-capability-candidates-v1',
        'p_generator_version': 'admin-ai-learning-seeds-v1',
      },
    );
    if (raw is! String || raw.trim().isEmpty) {
      throw const FormatException('Invalid learning generation job id');
    }
    return raw;
  }

  Future<Map<String, dynamic>> runCapabilityGenerationJob(String jobId) async {
    final response = await _db.functions.invoke(
      'admin-ai-learning-worker',
      body: <String, dynamic>{'job_id': jobId},
    );
    if (response.status < 200 || response.status >= 300) {
      throw StateError('Learning worker returned HTTP ${response.status}');
    }
    return _map(response.data);
  }

  Future<Map<String, dynamic>> reviewCorpusExamples({
    required List<String> utteranceIds,
    required String action,
    String? reason,
  }) async {
    final ids = utteranceIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    if (ids.isEmpty || ids.length > 100) {
      throw ArgumentError.value(utteranceIds.length, 'utteranceIds');
    }
    final raw = await _db.rpc(
      'admin_ai_learning_corpus_review_examples',
      params: <String, dynamic>{
        'p_utterance_ids': ids,
        'p_action': action,
        'p_reason': _blankToNull(reason),
      },
    );
    return _map(raw);
  }

  Future<Map<String, dynamic>> controlGenerationJob({
    required String jobId,
    required String action,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_learning_generation_job_control',
      params: <String, dynamic>{'p_job_id': jobId, 'p_action': action},
    );
    return _map(raw);
  }

  Future<List<Map<String, dynamic>>> loadCorpusReviewHistory({
    required String target,
    required String targetId,
    DateTime? beforeAt,
    String? beforeId,
    int limit = 50,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_learning_review_history',
      params: <String, dynamic>{
        'p_target': target,
        'p_target_id': targetId,
        'p_before_at': beforeAt?.toUtc().toIso8601String(),
        'p_before_id': _blankToNull(beforeId),
        'p_limit': limit.clamp(1, 100).toInt(),
      },
    );
    return _rows(raw);
  }

  Future<AiKnowledgeVersion> _transition(
    AiKnowledgeVersion version,
    String action, {
    String? reason,
  }) async {
    final raw = await _db.rpc(
      'admin_ai_knowledge_version_transition',
      params: <String, dynamic>{
        'p_version_id': version.id,
        'p_action': action,
        'p_expected_updated_at': version.updatedAt.toUtc().toIso8601String(),
        'p_reason': _blankToNull(reason),
      },
    );
    return AiKnowledgeVersion.fromJson(_map(raw));
  }

  static Map<String, dynamic> _map(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid knowledge version');
    return Map<String, dynamic>.from(raw);
  }

  static List<Map<String, dynamic>> _rows(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  static String? _blankToNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
