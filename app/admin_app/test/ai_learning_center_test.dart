import 'package:admin_app/features/ai_knowledge/data/ai_knowledge_training_repository.dart';
import 'package:admin_app/features/ai_knowledge/domain/entities/ai_knowledge_version.dart';
import 'package:admin_app/features/ai_knowledge/presentation/widgets/ai_learning_center.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _TrainingRepositoryFake extends AiKnowledgeTrainingRepository {
  _TrainingRepositoryFake(this.versions);

  final List<AiKnowledgeVersion> versions;

  @override
  Future<List<AiKnowledgeVersion>> loadVersions({
    String? knowledgeKey,
    AiKnowledgeVersionStatus? status,
    int limit = 100,
  }) async => versions;

  @override
  Future<Map<String, dynamic>> loadOperationalLearningStats() async => {
    'draft': 2,
    'pending_review': 3,
    'approved': 4,
    'published': 7,
    'archived': 1,
    'intents': 5,
    'dialects': 3,
  };
}

AiKnowledgeVersion _publishedVersion() {
  final now = DateTime.utc(2026, 12, 22);
  return AiKnowledgeVersion(
    id: 'version-1',
    knowledgeKey: 'orders_search_en',
    kind: AiKnowledgeTrainingKind.example,
    version: 2,
    payload: const {
      'learning_schema_version': 1,
      'intent': 'orders.search',
      'dialect': 'en',
      'label': 'positive',
      'question_ar': 'ابحث عن طلب تجريبي',
      'question_en': 'Find the example order',
      'expected_steps': [],
    },
    status: AiKnowledgeVersionStatus.published,
    createdBy: 'author',
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  testWidgets('Learning Center shows server counts and published records', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiLearningCenter(
            canManage: false,
            repository: _TrainingRepositoryFake([_publishedVersion()]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Learning Center'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('Find the example order'), findsOneWidget);
    expect(find.text('Submit for review'), findsNothing);
  });

  testWidgets('Learning Center excludes legacy examples from this view', (
    tester,
  ) async {
    final legacy = _publishedVersion();
    final versions = [
      AiKnowledgeVersion(
        id: legacy.id,
        knowledgeKey: legacy.knowledgeKey,
        kind: legacy.kind,
        version: legacy.version,
        payload: const {
          'intent': 'legacy.reply',
          'question_ar': 'old',
          'question_en': 'old',
        },
        status: legacy.status,
        createdBy: legacy.createdBy,
        createdAt: legacy.createdAt,
        updatedAt: legacy.updatedAt,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiLearningCenter(
            canManage: false,
            repository: _TrainingRepositoryFake(versions),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No operational examples yet'), findsOneWidget);
  });
}
