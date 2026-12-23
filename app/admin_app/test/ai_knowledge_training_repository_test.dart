import 'package:admin_app/features/ai_knowledge/data/ai_knowledge_repository.dart';
import 'package:admin_app/features/ai_knowledge/data/ai_knowledge_training_repository.dart';
import 'package:admin_app/features/ai_knowledge/domain/entities/ai_knowledge_version.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/stub_supabase_client.dart';

void main() {
  group('AI knowledge training repository', () {
    test(
      'loads aggregated assistant provider usage through the admin RPC',
      () async {
        final client = StubSupabaseClient(
          payload: const <Map<String, dynamic>>[
            {
              'provider': 'gemini',
              'model': 'gemini-flash',
              'request_count': 5,
              'reported_usage_count': 4,
              'prompt_tokens': 40,
              'completion_tokens': 20,
              'total_tokens': 60,
            },
          ],
        );
        final repository = AiKnowledgeRepository(client);

        final usage = await repository.loadUsage();

        expect(usage, hasLength(1));
        expect(usage.single['total_tokens'], 60);
        expect(client.lastRpc, 'admin_ai_assistant_usage');
        expect(client.lastParams?['p_days'], 30);
      },
    );

    test(
      'saves separate customer and admin assistant keys and channel choices',
      () async {
        final client = StubSupabaseClient(payload: const <String, dynamic>{});
        final repository = AiKnowledgeRepository(client);

        await repository.saveConfig(
          customerProvider: 'gemini',
          customerModel: 'gemini-flash',
          customerBaseUrl:
              'https://generativelanguage.googleapis.com/v1beta/openai',
          adminProvider: 'openai',
          adminModel: 'gpt-4o-mini',
          adminBaseUrl: 'https://api.openai.com/v1',
          systemPrompt: '',
          tone: 'friendly',
          maxReplyChars: 700,
          fallbackReply: '',
          enabled: true,
          customerApiKey: 'customer-key',
          adminApiKey: 'admin-key',
          useCustomerKey: true,
          useAdminKey: false,
        );

        expect(client.lastRpc, 'admin_ai_assistant_save_config');
        expect(client.lastParams?['p_customer_api_key'], 'customer-key');
        expect(client.lastParams?['p_admin_api_key'], 'admin-key');
        expect(client.lastParams?['p_use_customer_key'], isTrue);
        expect(client.lastParams?['p_use_admin_key'], isFalse);
        expect(client.lastParams?['p_customer_provider'], 'gemini');
        expect(client.lastParams?['p_admin_provider'], 'openai');
        expect(client.lastParams?['p_admin_model'], 'gpt-4o-mini');
      },
    );

    test('creates a typed draft through the admin-only version API', () async {
      final client = StubSupabaseClient(payload: _version(status: 'draft'));
      final repository = AiKnowledgeTrainingRepository(client);

      final draft = await repository.saveDraft(
        knowledgeKey: 'opening_hours',
        kind: AiKnowledgeTrainingKind.article,
        payload: const {
          'title_ar': 'ساعات العمل',
          'title_en': 'Opening hours',
          'body_ar': 'تختلف حسب الفرع.',
          'body_en': 'Hours vary by branch.',
        },
      );

      expect(draft.status, AiKnowledgeVersionStatus.draft);
      expect(draft.knowledgeKey, 'opening_hours');
      expect(client.lastRpc, 'admin_ai_knowledge_version_save_draft');
      expect(client.lastParams?['p_kind'], 'article');
      expect(client.lastParams?['p_payload'], contains('title_ar'));
    });

    test('transition binds an approval to a specific version and timestamp', () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_ai_knowledge_version_transition': _version(
            status: 'pending_review',
          ),
        },
      );
      final repository = AiKnowledgeTrainingRepository(client);
      final draft = AiKnowledgeVersion.fromJson(_version(status: 'draft'));

      final pending = await repository.submitForReview(draft);

      expect(pending.status, AiKnowledgeVersionStatus.pendingReview);
      expect(
        client.params['admin_ai_knowledge_version_transition'],
        containsPair('p_version_id', draft.id),
      );
      expect(
        client.params['admin_ai_knowledge_version_transition'],
        containsPair('p_action', 'submit'),
      );
      expect(
        client
            .params['admin_ai_knowledge_version_transition']?['p_expected_updated_at'],
        isNotNull,
      );
    });

    test(
      'published admin search uses a separate RPC from shared knowledge',
      () async {
        final client = StubSupabaseClient(
          payload: const <Map<String, dynamic>>[
            {'knowledge_key': 'opening_hours', 'kind': 'article', 'version': 2},
          ],
        );
        final repository = AiKnowledgeTrainingRepository(client);

        final results = await repository.searchPublished('opening hours');

        expect(results, hasLength(1));
        expect(client.lastRpc, 'admin_ai_knowledge_search_published');
        expect(client.lastParams?['p_query'], 'opening hours');
      },
    );

    test(
      'loads normalized corpus pages with bounded keyset RPC parameters',
      () async {
        final client = StubSupabaseClient(
          payload: const <Map<String, dynamic>>[
            {
              'id': 'utterance-1',
              'scenario_id': 'scenario-1',
              'status': 'candidate',
            },
          ],
        );
        final repository = AiKnowledgeTrainingRepository(client);

        final rows = await repository.loadCorpusUtterances(
          afterId: 'utterance-0',
          status: 'candidate',
          domain: 'orders',
          query: 'find order',
          limit: 1000,
        );

        expect(rows.single['scenario_id'], 'scenario-1');
        expect(client.lastRpc, 'admin_ai_learning_utterance_page');
        expect(client.lastParams?['p_after_id'], 'utterance-0');
        expect(client.lastParams?['p_status'], 'candidate');
        expect(client.lastParams?['p_domain'], 'orders');
        expect(client.lastParams?['p_query'], 'find order');
        expect(client.lastParams?['p_limit'], 100);
      },
    );

    test(
      'loads database measured scheduler state through the admin RPC',
      () async {
        final client = StubSupabaseClient(
          payload: const <String, dynamic>{
            'enabled': false,
            'database_bytes': 46137344,
            'max_database_bytes': 471859200,
            'generated_last_hour': 0,
          },
        );
        final repository = AiKnowledgeTrainingRepository(client);

        final status = await repository.loadSchedulerStatus();

        expect(status['database_bytes'], 46137344);
        expect(client.lastRpc, 'admin_ai_learning_scheduler_status');
      },
    );

    test(
      'scheduler disable sends no project credentials from a local client',
      () async {
        final client = StubSupabaseClient(
          payload: const <String, dynamic>{
            'enabled': false,
            'scheduled': false,
          },
        );
        final repository = AiKnowledgeTrainingRepository(client);

        await repository.setLearningSchedulerEnabled(false);

        expect(client.lastRpc, 'admin_ai_learning_scheduler_set_enabled');
        expect(client.lastParams, {
          'p_enabled': false,
          'p_project_url': null,
          'p_publishable_key': null,
        });
      },
    );

    test(
      'creates a capability candidate job with the pinned generator version',
      () async {
        final client = StubSupabaseClient(
          payload: '98a00000-0000-4000-8000-000000000099',
        );
        final repository = AiKnowledgeTrainingRepository(client);

        final jobId = await repository.createCapabilityGenerationJob();

        expect(jobId, '98a00000-0000-4000-8000-000000000099');
        expect(client.lastRpc, 'admin_ai_learning_generation_job_create');
        expect(client.lastParams, {
          'p_dataset_version': 'admin-ai-capability-candidates-v1',
          'p_generator_version': 'admin-ai-learning-seeds-v1',
        });
      },
    );

    test('rejects an invalid candidate job id returned by the RPC', () async {
      final client = StubSupabaseClient(payload: <String, dynamic>{});
      final repository = AiKnowledgeTrainingRepository(client);

      await expectLater(
        repository.createCapabilityGenerationJob(),
        throwsFormatException,
      );
    });

    test(
      'submits an utterance and its canonical scenario as one review action',
      () async {
        final client = StubSupabaseClient(
          payload: const <String, dynamic>{
            'action': 'reject',
            'scenarios': 1,
            'utterances': 1,
          },
        );
        final repository = AiKnowledgeTrainingRepository(client);

        final result = await repository.reviewCorpusExamples(
          utteranceIds: const ['utterance-1'],
          action: 'reject',
          reason: 'Expected lookup was not represented',
        );

        expect(result['utterances'], 1);
        expect(client.lastRpc, 'admin_ai_learning_corpus_review_examples');
        expect(client.lastParams?['p_utterance_ids'], ['utterance-1']);
        expect(client.lastParams?['p_action'], 'reject');
        expect(
          client.lastParams?['p_reason'],
          'Expected lookup was not represented',
        );
      },
    );

    test(
      'rejects unknown lifecycle states instead of silently mapping them',
      () {
        expect(
          () => AiKnowledgeVersion.fromJson(_version(status: 'approved-ish')),
          throwsFormatException,
        );
      },
    );
  });
}

Map<String, dynamic> _version({required String status}) => {
  'id': '98a00000-0000-4000-8000-000000000001',
  'knowledge_key': 'opening_hours',
  'kind': 'article',
  'version': 1,
  'payload': {
    'title_ar': 'ساعات العمل',
    'title_en': 'Opening hours',
    'body_ar': 'تختلف حسب الفرع.',
    'body_en': 'Hours vary by branch.',
  },
  'status': status,
  'created_by': '98a00000-0000-4000-8000-000000000002',
  'created_at': '2026-11-25T00:00:00Z',
  'updated_at': '2026-11-25T00:01:00Z',
};
