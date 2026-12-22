import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/features/ai_knowledge/data/ai_knowledge_repository.dart';
import 'package:admin_app/features/ai_knowledge/presentation/pages/ai_knowledge_page.dart';

class _AiKnowledgeRepositoryFake extends AiKnowledgeRepository {
  @override
  Future<Map<String, dynamic>> loadConfig() async => {
    'enabled': true,
    'provider': 'gemini',
    'model': 'gemini-flash',
    'base_url': '',
    'system_prompt': '',
    'tone': 'friendly',
    'max_reply_chars': 700,
    'fallback_reply': '',
    'has_customer_api_key': true,
    'has_admin_api_key': true,
    'has_api_key': false,
    'use_customer_key': true,
    'use_admin_key': true,
  };

  @override
  Future<List<Map<String, dynamic>>> loadArticles({
    String? search,
    int limit = 200,
  }) async => const [];

  @override
  Future<List<Map<String, dynamic>>> loadReplyExamples() async => const [];

  @override
  @override
  Future<Map<String, dynamic>> testProviderKey({
    required String channel,
    required String provider,
    required String model,
    required String baseUrl,
    String? apiKey,
  }) async => {'ok': true, 'channel': channel};

  @override
  Future<Map<String, dynamic>> testAdminToolCalling({
    required String provider,
    required String model,
    required String baseUrl,
    String? apiKey,
  }) async => {'ok': true, 'supportsNativeTools': true};

  @override
  Future<List<Map<String, dynamic>>> loadUsage({int days = 30}) async => const [
    {
      'provider': 'gemini',
      'model': 'gemini-flash',
      'request_count': 3,
      'reported_usage_count': 2,
      'prompt_tokens': 14,
      'completion_tokens': 6,
      'total_tokens': 20,
      'latency_sample_count': 2,
      'latency_total_ms': 480,
    },
  ];

  @override
  Future<AiActivitySummary> loadActivitySummary() async =>
      AiActivitySummary.fromConversations(
        const [
          {
            'messages': [
              {
                'role': 'assistant',
                'task': {
                  'state': 'completed',
                  'executions': [
                    {'tool': 'get_order_metrics', 'ok': true},
                  ],
                },
              },
              {
                'role': 'assistant',
                'task': {
                  'state': 'partially_completed',
                  'executions': [
                    {'tool': 'get_product_stock', 'ok': false},
                  ],
                },
              },
            ],
          },
        ],
        serverSummary: const {
          'provenance': 'server_agent_task_execution',
          'runs': 2,
          'completed': 1,
          'partial': 0,
          'blocked': 0,
          'pending': 1,
          'running': 0,
          'steps': 4,
          'completed_steps': 3,
          'failed_steps': 0,
          'pending_steps': 1,
        },
      );

  @override
  Future<Map<String, dynamic>> loadCapabilities() async => {
    'total': 2,
    'readOnly': 1,
    'confirmationGated': 1,
    'capabilities': [
      {
        'name': 'get_product_performance',
        'description': 'Read product sales aggregates.',
        'domain': 'orders',
        'permission': 'orders.read',
        'risk': 'read_only',
        'parameters': {
          'properties': {'from': {}, 'until': {}, 'branch_id': {}},
          'required': [],
        },
      },
      {
        'name': 'prepare_product_update',
        'description': 'Prepare a product change for approval.',
        'domain': 'catalog',
        'permission': 'catalog.product.write',
        'risk': 'write_preview',
        'requiresContext': 'catalog_search',
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> loadEvaluationCases() async => {
    'count': 2,
    'source': 'fixture',
    'liveModelEvaluated': false,
    'liveDatabaseEvaluated': false,
    'cases': [
      {
        'id': 'product_stock_en',
        'domain': 'inventory',
        'language': 'en',
        'messages': [
          {'role': 'user', 'content': 'Check stock for iced latte.'},
        ],
        'expectedCapabilities': [
          'get_product_performance',
          'get_product_stock',
        ],
        'expectedClarification': false,
        'expectedConfirmation': false,
        'expectedOutcome': 'supported',
        'expectedUnsupportedDomains': [],
        'multiStep': true,
      },
      {
        'id': 'campaign_unsupported_ar',
        'domain': 'marketing',
        'language': 'ar_egyptian',
        'messages': [
          {'role': 'user', 'content': 'اكتب مسودة حملة تسويقية.'},
        ],
        'expectedCapabilities': [],
        'expectedClarification': false,
        'expectedConfirmation': false,
        'expectedOutcome': 'unsupported',
        'expectedUnsupportedDomains': ['marketing campaign drafting'],
        'multiStep': false,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> validateEvaluationCase(String caseId) async => {
    'caseId': caseId,
    'valid': true,
    'mode': 'fixture_validation',
    'liveModelEvaluated': false,
    'liveDatabaseEvaluated': false,
    'checks': [
      {
        'check': 'capabilities_registered',
        'passed': true,
        'detail': 'Every expected tool exists in the server registry.',
      },
    ],
  };
}

class _TextOnlyToolRepository extends _AiKnowledgeRepositoryFake {
  @override
  Future<Map<String, dynamic>> testAdminToolCalling({
    required String provider,
    required String model,
    required String baseUrl,
    String? apiKey,
  }) async =>
      throw const AiProviderKeyTestException('native_tool_calling_unavailable');
}

class _RecoveringActivityRepository extends _AiKnowledgeRepositoryFake {
  bool unavailable = true;

  @override
  Future<AiActivitySummary> loadActivitySummary() async {
    if (unavailable) {
      throw const FormatException('conversation RPC unavailable');
    }
    return super.loadActivitySummary();
  }
}

void main() {
  test('activity summary counts retained assistant task traces only', () {
    final summary = AiActivitySummary.fromConversations(
      const [
        {
          'messages': [
            {
              'role': 'user',
              'task': {'state': 'completed'},
            },
            {
              'role': 'assistant',
              'task': {
                'state': 'blocked',
                'executions': [
                  {'ok': true},
                  {'ok': false},
                  {'ok': 'invalid'},
                ],
              },
            },
          ],
        },
        {'messages': []},
      ],
      serverSummary: const {
        'provenance': 'server_agent_task_execution',
        'runs': 2,
        'completed': 1,
        'partial': 0,
        'blocked': 0,
        'pending': 1,
        'running': 0,
        'cancelled': 1,
        'steps': 4,
        'failed_steps': 0,
      },
    );
    expect(summary.conversations, 2);
    expect(summary.completed, 0);
    expect(summary.blocked, 1);
    expect(summary.toolSteps, 2);
    expect(summary.failedSteps, 1);
    expect(summary.serverRuns, 2);
    expect(summary.serverCompleted, 1);
    expect(summary.serverPending, 1);
    expect(summary.serverCancelled, 1);
  });

  testWidgets('provider secrets are managed outside the admin app', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final search = AdminSearchController();
    addTearDown(search.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1200,
            height: 1500,
            child: AiKnowledgePage(
              searchController: search,
              canManage: true,
              repository: _AiKnowledgeRepositoryFake(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.aiKnowledgeKeysTitle), findsOneWidget);
    expect(
      find.textContaining(
        'Provider credentials are managed only as Supabase server-side secrets.',
      ),
      findsOneWidget,
    );
    expect(find.text(S.aiKnowledgeTestKey), findsNothing);
    expect(find.text(S.aiKnowledgeTestTools), findsNothing);
    expect(find.text(S.aiKnowledgeKeyConfigured), findsNothing);
  });

  testWidgets('admin settings do not expose client-side key test controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final search = AdminSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiKnowledgePage(
            searchController: search,
            canManage: true,
            repository: _AiKnowledgeRepositoryFake(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(S.aiKnowledgeAdminChannel), findsOneWidget);
    expect(find.text(S.aiKnowledgeTestTools), findsNothing);
    expect(find.text(S.aiKnowledgeTestKey), findsNothing);
  });

  testWidgets('text-only admin model uses the same server-managed secrets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final search = AdminSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiKnowledgePage(
            searchController: search,
            canManage: true,
            repository: _TextOnlyToolRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(S.aiKnowledgeKeysTitle), findsOneWidget);
    expect(find.text(S.aiKnowledgeTestTools), findsNothing);
    expect(find.text(S.aiKnowledgeTestKey), findsNothing);
  });

  testWidgets('AI knowledge settings and provider usage are visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final search = AdminSearchController();
    addTearDown(search.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1200,
            height: 1100,
            child: AiKnowledgePage(
              searchController: search,
              canManage: true,
              repository: _AiKnowledgeRepositoryFake(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.aiKnowledgeSettingsTab), findsOneWidget);
    expect(find.text(S.aiKnowledgeSettingsHint), findsOneWidget);
    expect(find.text(S.aiKnowledgeProviderTitle), findsOneWidget);
    expect(find.text(S.aiKnowledgeKeysTitle), findsOneWidget);
    expect(
      find.textContaining(
        'Provider credentials are managed only as Supabase server-side secrets.',
      ),
      findsOneWidget,
    );
    expect(find.text(S.aiKnowledgeCustomerChannel), findsOneWidget);
    expect(find.text(S.aiKnowledgeAdminChannel), findsOneWidget);
    expect(find.text(S.aiKnowledgeUseCustomerKey), findsNothing);
    expect(find.text(S.aiKnowledgeUseAdminKey), findsNothing);
    expect(find.text(S.aiKnowledgeTestKey), findsNothing);
    expect(find.text(S.aiKnowledgeTestTools), findsNothing);
    expect(find.text(S.aiUsageTitle), findsNothing);
  });

  testWidgets('monitoring shows scoped saved activity and provider usage', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final search = AdminSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1200,
            height: 1100,
            child: AiKnowledgePage(
              searchController: search,
              canManage: true,
              repository: _AiKnowledgeRepositoryFake(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monitoring'));
    await tester.pumpAndSettle();
    expect(find.text('Admin assistant activity'), findsOneWidget);
    expect(find.text('Server execution checkpoints'), findsOneWidget);
    expect(find.text('Server tasks'), findsOneWidget);
    expect(find.text('Awaiting confirmation'), findsOneWidget);
    expect(find.text('Cancelled plans'), findsOneWidget);
    expect(
      find.textContaining('write steps complete only after a database receipt'),
      findsOneWidget,
    );
    expect(find.text('Completed tasks'), findsOneWidget);
    expect(find.text('Failed steps'), findsOneWidget);
    expect(find.text(S.aiUsageTitle), findsOneWidget);
    expect(find.text('gemini · gemini-flash'), findsOneWidget);
    expect(find.text('Mean provider latency (ms)'), findsOneWidget);
    expect(find.textContaining('240 ms'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('monitoring distinguishes RPC failure and retries', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final search = AdminSearchController();
    addTearDown(search.dispose);
    final repository = _RecoveringActivityRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1200,
            height: 1100,
            child: AiKnowledgePage(
              searchController: search,
              canManage: true,
              repository: repository,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monitoring'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Saved activity is unavailable'),
      findsOneWidget,
    );
    expect(find.text('Completed tasks'), findsNothing);
    repository.unavailable = false;
    await tester.tap(find.text('Refresh activity'));
    await tester.pumpAndSettle();
    expect(find.text('Completed tasks'), findsOneWidget);
    expect(find.textContaining('Saved activity is unavailable'), findsNothing);
    repository.unavailable = true;
    await tester.tap(find.text(S.refresh));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Saved activity is unavailable'),
      findsOneWidget,
    );
  });

  testWidgets('AI knowledge workspace adapts to a compact mobile layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final search = AdminSearchController();
    addTearDown(search.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 900,
            child: AiKnowledgePage(
              searchController: search,
              canManage: true,
              repository: _AiKnowledgeRepositoryFake(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.aiKnowledgeSettingsTab), findsOneWidget);
    expect(find.text(S.aiKnowledgeArticlesNavHint), findsNothing);
    expect(find.byType(OverflowBar), findsNothing);
    await tester.ensureVisible(find.text('Monitoring'));
    await tester.tap(find.text('Monitoring'));
    await tester.pumpAndSettle();
    expect(find.text('Admin assistant activity'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('capability control center loads real registry metadata', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final search = AdminSearchController();
    addTearDown(search.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1200,
            height: 1100,
            child: AiKnowledgePage(
              searchController: search,
              canManage: true,
              repository: _AiKnowledgeRepositoryFake(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final capabilitiesTab = find.text('Capabilities');
    expect(capabilitiesTab, findsOneWidget);
    await tester.tap(capabilitiesTab);
    await tester.pumpAndSettle();

    expect(find.text('Registered agent capabilities'), findsOneWidget);
    expect(find.text('get_product_performance'), findsOneWidget);
    expect(find.text('orders.read'), findsOneWidget);
    expect(find.text('Input: from'), findsOneWidget);
    expect(find.text('prepare_product_update'), findsOneWidget);
    expect(find.text('Approval required'), findsOneWidget);
    expect(
      find.textContaining('Needs context: catalog_search'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('evaluation lab labels fixtures separately from live results', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final search = AdminSearchController();
    addTearDown(search.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1200,
            height: 1400,
            child: AiKnowledgePage(
              searchController: search,
              canManage: true,
              repository: _AiKnowledgeRepositoryFake(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evaluation Lab'));
    await tester.pumpAndSettle();

    expect(find.text('Evaluation fixtures'), findsOneWidget);
    expect(find.text('Check stock for iced latte.'), findsOneWidget);
    expect(find.text('Expected capabilities'), findsOneWidget);
    expect(find.text('No registered tool'), findsNothing);
    expect(
      find.textContaining(
        'Browsing does not call a model or read business data',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Validate fixture integrity'));
    await tester.pumpAndSettle();
    expect(
      find.text('Fixture matches the capability registry'),
      findsOneWidget,
    );
    expect(find.textContaining('Structural check only'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
