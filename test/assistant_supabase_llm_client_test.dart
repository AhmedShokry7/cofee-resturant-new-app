import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/assistant/data/llm/supabase_llm_client.dart';

void main() {
  test(
    'SupabaseLlmClient returns null when Supabase is not configured',
    () async {
      final client = const SupabaseLlmClient();
      final reply = await client.complete(
        system: 'system',
        history: const [],
        query: 'hello',
      );
      expect(reply, isNull);
    },
  );

  test('a missing provider is a cooldown, not a permanent latch', () {
    addTearDown(SupabaseLlmClient.debugResetProvider);

    // The backend said "not configured" a minute ago: the cooldown has passed,
    // so the app asks again (the operator may have fixed it without a deploy).
    SupabaseLlmClient.debugSetProviderMissing(
      until: DateTime.now().subtract(const Duration(minutes: 1)),
    );
    expect(SupabaseLlmClient.providerMissing, isFalse);

    // Said just now: the app skips the call until the cooldown passes.
    SupabaseLlmClient.debugSetProviderMissing(
      until: DateTime.now().add(SupabaseLlmClient.providerCooldown),
    );
    expect(SupabaseLlmClient.providerMissing, isTrue);
  });

  test('forwards the current server conversation id', () async {
    Map<String, dynamic>? captured;
    final client = SupabaseLlmClient(
      functionInvoker: (_, body) async {
        captured = body;
        return (
          status: 200,
          data: {
            'text': 'Grounded reply',
            'task': {
              'id': '123e4567-e89b-42d3-a456-426614174001',
              'state': 'completed',
            },
          },
        );
      },
    );
    final reply = await client.complete(
      system: 'system',
      history: const [],
      query: 'What is available?',
      conversationId: '123e4567-e89b-42d3-a456-426614174001',
      resumeTaskId: '123e4567-e89b-42d3-a456-426614174002',
    );
    expect(reply?.text, 'Grounded reply');
    expect(captured?['conversationId'], '123e4567-e89b-42d3-a456-426614174001');
    expect(captured?['resumeTaskId'], '123e4567-e89b-42d3-a456-426614174002');
    expect(reply?.taskId, '123e4567-e89b-42d3-a456-426614174001');
    expect(reply?.taskState, 'completed');
  });

  test('cancels only a valid task through the Customer Agent route', () async {
    Map<String, dynamic>? captured;
    const taskId = '123e4567-e89b-42d3-a456-426614174001';
    final client = SupabaseLlmClient(
      branchIdProvider: () => '123e4567-e89b-42d3-a456-426614174002',
      functionInvoker: (_, body) async {
        captured = body;
        return (
          status: 200,
          data: {
            'task_id': taskId,
            'state': 'cancelled',
            'cancelled': true,
            'provenance': 'server_customer_agent_task_execution',
          },
        );
      },
    );
    expect(await client.cancelCustomerAgentTask(taskId), isTrue);
    expect(captured?['assistantMode'], 'customer_agent');
    expect(captured?['customerTaskAction'], 'cancel');
    expect(captured?['taskId'], taskId);
    expect(await client.cancelCustomerAgentTask('invalid'), isFalse);
  });

  test('reads only the server task state for a valid task', () async {
    Map<String, dynamic>? captured;
    const taskId = '123e4567-e89b-42d3-a456-426614174001';
    final client = SupabaseLlmClient(
      branchIdProvider: () => '123e4567-e89b-42d3-a456-426614174002',
      functionInvoker: (_, body) async {
        captured = body;
        return (
          status: 200,
          data: {
            'task_id': taskId,
            'state': 'completed',
            'result_text': 'Verified background result',
            'result_sources': [
              {
                'source_type': 'product',
                'source_id': 'product-1',
                'title': 'Coffee',
                'body': 'Available',
                'score': 0.9,
              },
            ],
            'provenance': 'server_customer_agent_task_execution',
          },
        );
      },
    );
    final task = await client.getCustomerAgentTaskState(taskId);
    expect(task?.state, 'completed');
    expect(task?.resultText, 'Verified background result');
    expect(task?.sources.single.sourceId, 'product-1');
    expect(captured?['customerTaskAction'], 'get');
    expect(captured?['taskId'], taskId);
    expect(await client.getCustomerAgentTaskState('invalid'), isNull);
  });

  test('labels a server-reported idle running task stale', () async {
    const taskId = '123e4567-e89b-42d3-a456-426614174001';
    final client = SupabaseLlmClient(
      branchIdProvider: () => '123e4567-e89b-42d3-a456-426614174002',
      functionInvoker: (_, _) async => (
        status: 200,
        data: {
          'task_id': taskId,
          'state': 'running',
          'stale': true,
          'provenance': 'server_customer_agent_task_execution',
        },
      ),
    );
    expect((await client.getCustomerAgentTaskState(taskId))?.state, 'stale');
  });
}
