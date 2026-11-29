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
  Future<List<Map<String, dynamic>>> loadUsage({int days = 30}) async => const [
    {
      'provider': 'gemini',
      'model': 'gemini-flash',
      'request_count': 3,
      'reported_usage_count': 2,
      'prompt_tokens': 14,
      'completion_tokens': 6,
      'total_tokens': 20,
    },
  ];
}

class _FailingKeyTestRepository extends _AiKnowledgeRepositoryFake {
  @override
  Future<Map<String, dynamic>> testProviderKey({
    required String channel,
    required String provider,
    required String model,
    required String baseUrl,
    String? apiKey,
  }) async => throw const AiProviderKeyTestException('provider_unavailable');
}

void main() {
  testWidgets('a failed key test names its real cause beside the channel', (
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
              repository: _FailingKeyTestRepository(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final testButton = find.text(S.aiKnowledgeTestKey).first;
    await tester.ensureVisible(testButton);
    await tester.tap(testButton);
    await tester.pumpAndSettle();

    expect(
      find.text(S.aiKnowledgeKeyTestReason('provider_unavailable')),
      findsOneWidget,
    );
    expect(find.text(S.aiKnowledgeKeyTestFailed), findsNothing);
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
    expect(find.text(S.aiKnowledgeKeyConfigured), findsNWidgets(2));
    expect(find.text(S.aiKnowledgeCustomerChannel), findsNWidgets(2));
    expect(find.text(S.aiKnowledgeAdminChannel), findsNWidgets(2));
    expect(find.text(S.aiKnowledgeUseCustomerKey), findsOneWidget);
    expect(find.text(S.aiKnowledgeUseAdminKey), findsOneWidget);
    expect(find.text(S.aiKnowledgeTestKey), findsNWidgets(2));
    expect(find.text(S.aiUsageTitle), findsOneWidget);
    expect(find.text('gemini · gemini-flash'), findsOneWidget);
    expect(find.textContaining('20'), findsWidgets);
    expect(find.text(S.aiUsageBillingNote), findsOneWidget);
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
    expect(tester.takeException(), isNull);
  });
}
