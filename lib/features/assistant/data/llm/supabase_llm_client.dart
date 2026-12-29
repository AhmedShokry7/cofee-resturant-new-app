import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/assistant/data/assistant_retrieval.dart';
import 'package:new_coffee/features/assistant/data/llm/llm_client.dart';
import 'package:new_coffee/features/assistant/data/llm/llm_reply_sanitizer.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

typedef SupabaseFunctionInvoker = Future<({int status, Object? data})> Function(
  String functionName,
  Map<String, dynamic> body,
);

/// LLM client that talks to the project's own Supabase Edge Function
/// (`ai-assistant`) instead of a provider directly. The provider API key
/// stays server-side; the Flutter app only sends the conversation and
/// receives the assistant reply.
class SupabaseLlmClient implements LlmClient, CustomerAgentTaskClient {
  const SupabaseLlmClient({
    this.functionName = 'ai-assistant',
    this.timeout = const Duration(seconds: 15),
    this.functionInvoker,
    this.branchIdProvider,
  });

  final String functionName;
  final Duration timeout;
  final String? Function()? branchIdProvider;

  /// Optional function transport used by deterministic payload tests.
  final SupabaseFunctionInvoker? functionInvoker;

  /// How long the app stops asking after the backend says "no provider".
  ///
  /// A 503 can be transient (a deploy in flight), and the operator can
  /// configure the provider server-side without redeploying the function — so
  /// this is a short cooldown, not a latch that disables the model for the
  /// whole app session.
  static const Duration providerCooldown = Duration(minutes: 5);

  static DateTime? _providerMissingUntil;

  /// How long the app stops asking after the backend reports rate limiting
  /// (429): shorter than the missing-provider cooldown, because a quota
  /// window usually resets sooner than a configuration gets fixed.
  static const Duration rateLimitCooldown = Duration(seconds: 60);

  static DateTime? _rateLimitedUntil;

  /// Whether the backend recently said it has no provider.
  ///
  /// Exposed so the app can skip the call during the cooldown; it turns false
  /// again on its own once the cooldown passes.
  static bool get providerMissing {
    final until = _providerMissingUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  /// Whether the backend recently reported rate limiting (429).
  static bool get rateLimited {
    final until = _rateLimitedUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  @visibleForTesting
  static void debugSetProviderMissing({required DateTime until}) =>
      _providerMissingUntil = until;

  @visibleForTesting
  static void debugResetProvider() => _providerMissingUntil = null;

  /// True when the edge function answered "no provider is configured".
  static bool _isProviderMissing(Object? details) {
    if (details is Map) {
      final message = details['error']?.toString().toLowerCase() ?? '';
      return message.contains('not configured');
    }
    return false;
  }

  @override
  Future<LlmReply?> complete({
    required String system,
    required List<Map<String, String>> history,
    required String query,
    String? conversationId,
    String? resumeTaskId,
    bool learn = true,
    bool personal = false,
    bool webSearch = false,
    bool captureKnowledgeGap = false,
  }) async {
    final invokeForTest = functionInvoker;
    if (invokeForTest == null && !SupabaseService.isConfigured) return null;
    if (providerMissing || rateLimited) return null;
    final agentBranchId =
        !webSearch &&
            SupabaseService.isReady &&
            SupabaseService.client.auth.currentUser != null
        ? branchIdProvider?.call()
        : null;
    final body = <String, dynamic>{
      if (agentBranchId != null && agentBranchId.isNotEmpty) ...{
        'assistantMode': 'customer_agent',
        'branchId': agentBranchId,
      },
      'messages': <Map<String, String>>[
        <String, String>{'role': 'system', 'content': system},
        ...history,
        <String, String>{'role': 'user', 'content': query},
      ],
      if (conversationId != null && conversationId.isNotEmpty)
        'conversationId': conversationId,
      if (resumeTaskId != null && resumeTaskId.isNotEmpty)
        'resumeTaskId': resumeTaskId,
      // The edge function derives any shared key from the final user message.
      'learn': learn,
      // An answer built on this customer's own memories must not join
      // the cache the next customer reads.
      if (personal) 'personal': true,
      // Reading the web is allowed per customer, never for all of them.
      if (webSearch) 'webSearch': true,
      if (captureKnowledgeGap) 'captureKnowledgeGap': true,
    };
    // One bounded retry for transient failures only (timeout or a 5xx from
    // the function): a rate-limited or rejected request is not retried, it
    // sets its cooldown instead.
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final ({int status, Object? data}) response;
        if (invokeForTest == null) {
          final functionResponse = await SupabaseService.client.functions
              .invoke(functionName, body: body)
              .timeout(timeout);
          response = (
            status: functionResponse.status,
            data: functionResponse.data,
          );
        } else {
          response = await invokeForTest(functionName, body).timeout(timeout);
        }
        if (response.status < 200 || response.status >= 300) return null;
        final data = response.data;
        if (data is! Map) return null;
        final rawText = data['text'];
        if (rawText is! String || rawText.trim().isEmpty) return null;
        // التعقيم أولًا ثم الحكم: ردٌّ يصير فارغًا بعد إزالة التنسيق
        // (إيموجي فقط مثلًا) يُعامل كغياب رد فيسقط للمحلي.
        final text = sanitizeLlmReply(rawText);
        if (text.trim().isEmpty) return null;
        final topic = data['topic'];
        final provider = data['provider'];
        return LlmReply(
          text: text,
          topic: topic is String && topic.trim().isNotEmpty
              ? topic.trim()
              : 'llm',
          provider: provider is String && provider.trim().isNotEmpty
              ? provider.trim()
              : null,
          sources: _parseSources(data['sources']),
          taskId: data['task'] is Map && data['task']['id'] is String
              ? data['task']['id'] as String
              : null,
          taskState: data['task'] is Map && data['task']['state'] is String
              ? data['task']['state'] as String
              : null,
        );
      } on FunctionException catch (error) {
        if (error.status == 503 && _isProviderMissing(error.details)) {
          _providerMissingUntil = DateTime.now().add(providerCooldown);
          return null;
        }
        if (error.status == 429) {
          _rateLimitedUntil = DateTime.now().add(rateLimitCooldown);
          return null;
        }
        if (attempt == 0 && error.status >= 500) {
          await Future<void>.delayed(const Duration(milliseconds: 700));
          continue;
        }
        return null;
      } catch (error, stackTrace) {
        if (attempt == 0 && error is TimeoutException) {
          await Future<void>.delayed(const Duration(milliseconds: 700));
          continue;
        }
        // Never log prompts, tokens, or message content.
        debugPrint('SupabaseLlmClient: request failed (${error.runtimeType})');
        debugPrintStack(stackTrace: stackTrace);
        return null;
      }
    }
    return null;
  }

  @override
  Future<bool> cancelCustomerAgentTask(String taskId) async {
    if (!RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(taskId)) {
      return false;
    }
    final branchId = branchIdProvider?.call();
    if (branchId == null || branchId.isEmpty) return false;
    if (functionInvoker == null && !SupabaseService.isConfigured) return false;
    try {
      final response = functionInvoker != null
          ? await functionInvoker!(functionName, {
              'assistantMode': 'customer_agent',
              'branchId': branchId,
              'customerTaskAction': 'cancel',
              'taskId': taskId,
            }).timeout(timeout)
          : await SupabaseService.client.functions
                .invoke(
                  functionName,
                  body: {
                    'assistantMode': 'customer_agent',
                    'branchId': branchId,
                    'customerTaskAction': 'cancel',
                    'taskId': taskId,
                  },
                )
                .timeout(timeout)
                .then((result) => (status: result.status, data: result.data));
      if (response.status != 200 || response.data is! Map) return false;
      final data = response.data as Map;
      return data['task_id'] == taskId &&
          data['provenance'] == 'server_customer_agent_task_execution' &&
          data['cancelled'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<CustomerAgentTaskSnapshot?> getCustomerAgentTaskState(
    String taskId,
  ) async {
    if (!RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(taskId)) {
      return null;
    }
    final branchId = branchIdProvider?.call();
    if (branchId == null || branchId.isEmpty) return null;
    if (functionInvoker == null && !SupabaseService.isConfigured) return null;
    try {
      final response = functionInvoker != null
          ? await functionInvoker!(functionName, {
              'assistantMode': 'customer_agent',
              'branchId': branchId,
              'customerTaskAction': 'get',
              'taskId': taskId,
            }).timeout(timeout)
          : await SupabaseService.client.functions
                .invoke(
                  functionName,
                  body: {
                    'assistantMode': 'customer_agent',
                    'branchId': branchId,
                    'customerTaskAction': 'get',
                    'taskId': taskId,
                  },
                )
                .timeout(timeout)
                .then((result) => (status: result.status, data: result.data));
      if (response.status != 200 || response.data is! Map) return null;
      final data = response.data as Map;
      const validStates = {
        'running',
        'completed',
        'partially_completed',
        'blocked',
        'cancelled',
      };
      if (data['task_id'] != taskId ||
          data['provenance'] != 'server_customer_agent_task_execution' ||
          !validStates.contains(data['state'])) {
        return null;
      }
      final state = data['state'] == 'running' && data['stale'] == true
          ? 'stale'
          : data['state'] as String;
      final rawResult = data['result_text'];
      return CustomerAgentTaskSnapshot(
        state: state,
        resultText: rawResult is String && rawResult.trim().isNotEmpty
            ? rawResult.trim()
            : null,
        sources: _parseSources(data['result_sources']),
      );
    } catch (_) {
      return null;
    }
  }
}

/// The sources the function read to write this answer, in the shape the
/// database returns them.
List<RetrievedSource> _parseSources(dynamic raw) {
  if (raw is! List) return const [];
  final sources = <RetrievedSource>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final source = RetrievedSource.fromRow(entry.cast<String, dynamic>());
    if (source != null) sources.add(source);
  }
  return sources;
}
