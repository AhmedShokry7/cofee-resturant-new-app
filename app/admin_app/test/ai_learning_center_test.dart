import 'package:admin_app/features/ai_knowledge/data/ai_knowledge_training_repository.dart';
import 'package:admin_app/features/ai_knowledge/domain/entities/ai_knowledge_version.dart';
import 'package:admin_app/features/ai_knowledge/presentation/widgets/ai_learning_center.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _TrainingRepositoryFake extends AiKnowledgeTrainingRepository {
  _TrainingRepositoryFake(
    this.versions, {
    this.corpusRow,
    this.jobRows = const [],
    this.schedulerOverrides = const {},
  });

  final List<AiKnowledgeVersion> versions;
  final Map<String, dynamic>? corpusRow;
  final List<Map<String, dynamic>> jobRows;
  final Map<String, dynamic> schedulerOverrides;
  final List<String> reviewActions = [];
  final List<String> generationJobActions = [];
  final List<List<int>> schedulerLimitUpdates = [];
  bool generationJobCreated = false;
  bool schedulerEnabled = false;
  final List<String> workerRuns = [];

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

  @override
  Future<Map<String, dynamic>> loadCorpusStats() async => {
    'candidate': 1,
    'pending_review': 2,
    'approved': 3,
    'published': 4,
    'unique_utterances': 10,
  };

  @override
  Future<List<Map<String, dynamic>>> loadCorpusUtterances({
    String? afterId,
    String? status,
    String? domain,
    String? dialect,
    String? query,
    int limit = 50,
  }) async => corpusRow == null ? const [] : [corpusRow!];

  @override
  Future<List<Map<String, dynamic>>> loadGenerationJobs({
    int limit = 50,
  }) async => jobRows;

  @override
  Future<Map<String, dynamic>> loadSchedulerStatus() async => {
    'enabled': schedulerEnabled,
    'database_bytes': 44 * 1024 * 1024,
    'max_database_bytes': 450 * 1024 * 1024,
    'database_limit_percent': 9.8,
    'max_batches_per_dispatch': 2,
    'generated_last_hour': 0,
    ...schedulerOverrides,
  };

  @override
  Future<Map<String, dynamic>> controlGenerationJob({
    required String jobId,
    required String action,
  }) async {
    generationJobActions.add('$jobId:$action');
    return {'job_id': jobId, 'action': action};
  }

  @override
  Future<Map<String, dynamic>> setLearningSchedulerEnabled(bool enabled) async {
    schedulerEnabled = enabled;
    return {'enabled': enabled, 'scheduled': enabled};
  }

  @override
  Future<Map<String, dynamic>> setLearningSchedulerLimits({
    required int maxDatabaseBytes,
    required int maxBatchesPerDispatch,
  }) async {
    schedulerLimitUpdates.add([maxDatabaseBytes, maxBatchesPerDispatch]);
    return {
      'max_database_bytes': maxDatabaseBytes,
      'max_batches_per_dispatch': maxBatchesPerDispatch,
    };
  }

  @override
  Future<String> createCapabilityGenerationJob() async {
    generationJobCreated = true;
    return 'job-1';
  }

  @override
  Future<Map<String, dynamic>> runCapabilityGenerationJob(String jobId) async {
    workerRuns.add(jobId);
    return {'ok': true, 'job_id': jobId, 'status': 'completed'};
  }

  @override
  Future<Map<String, dynamic>> reviewCorpusExamples({
    required List<String> utteranceIds,
    required String action,
    String? reason,
  }) async {
    reviewActions.add('$action:${reason ?? ''}');
    return const {'action': 'ok'};
  }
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

  testWidgets(
    'corpus submit delegates the atomic scenario review to the repository',
    (tester) async {
      final repository = _TrainingRepositoryFake(
        const [],
        corpusRow: const {
          'id': 'utterance-1',
          'scenario_id': 'scenario-1',
          'candidate_key': 'orders_search_en_1',
          'domain': 'orders',
          'source_tool': 'search_orders',
          'dialect': 'en',
          'utterance': 'Find the sample order',
          'status': 'candidate',
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AiLearningCenter(canManage: true, repository: repository),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Normalized learning corpus'), findsOneWidget);
      expect(find.text('Find the sample order'), findsOneWidget);
      final submit = find.text('Submit for review').last;
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(repository.reviewActions, ['submit:']);
    },
  );

  testWidgets(
    'corpus rejection requires a reason and stores it through the repository',
    (tester) async {
      final repository = _TrainingRepositoryFake(
        const [],
        corpusRow: const {
          'id': 'utterance-2',
          'scenario_id': 'scenario-2',
          'candidate_key': 'orders_search_en_2',
          'domain': 'orders',
          'source_tool': 'search_orders',
          'dialect': 'en',
          'utterance': 'Show the sample order',
          'status': 'pending_review',
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AiLearningCenter(canManage: true, repository: repository),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final reject = find.text('Reject').last;
      await tester.ensureVisible(reject);
      await tester.pumpAndSettle();
      await tester.tap(reject);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Wrong tool sequence',
      );
      await tester.tap(find.text('Reject').last);
      await tester.pumpAndSettle();

      expect(repository.reviewActions, ['reject:Wrong tool sequence']);
    },
  );

  testWidgets('Learning Center creates and runs a server candidate job', (
    tester,
  ) async {
    final repository = _TrainingRepositoryFake(const []);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiLearningCenter(canManage: true, repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final start = find.text('Generate capability candidates');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();

    expect(repository.generationJobCreated, isTrue);
    expect(repository.workerRuns, ['job-1']);
  });

  testWidgets(
    'Learning Center displays measured capacity and controls scheduler',
    (tester) async {
      final repository = _TrainingRepositoryFake(const []);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AiLearningCenter(canManage: true, repository: repository),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Database footprint'), findsOneWidget);
      expect(find.textContaining('44.0 / 450.0 MiB'), findsOneWidget);
      final toggle = find.byType(SwitchListTile);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(repository.schedulerEnabled, isTrue);
      expect(
        find.textContaining('checks the queue every minute'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'capacity pause blocks generation and resume while keeping cancellation',
    (tester) async {
      final repository = _TrainingRepositoryFake(
        const [],
        jobRows: const [
          {
            'id': 'job-capacity',
            'dataset_version': 'capability-v1',
            'status': 'paused',
            'inserted_count': 4,
            'generated_count': 5,
            'last_error_code': 'database_size_limit',
          },
        ],
        schedulerOverrides: const {
          'suspended_reason': 'database_size_limit',
          'database_bytes': 451 * 1024 * 1024,
          'max_database_bytes': 450 * 1024 * 1024,
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AiLearningCenter(canManage: true, repository: repository),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('reached its configured size limit'),
        findsOneWidget,
      );
      expect(find.textContaining('last batch was rolled back'), findsOneWidget);
      expect(find.text('resume'), findsNothing);
      expect(find.text('Run worker'), findsNothing);
      final create = find.widgetWithText(
        FilledButton,
        'Generate capability candidates',
      );
      expect(tester.widget<FilledButton>(create).onPressed, isNull);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );

      final cancel = find.text('cancel');
      await tester.ensureVisible(cancel);
      await tester.pumpAndSettle();
      await tester.tap(cancel);
      await tester.pumpAndSettle();

      expect(repository.generationJobActions, ['job-capacity:cancel']);
      expect(repository.workerRuns, isEmpty);

      final adjustLimits = find.text('Adjust resource limits');
      await tester.ensureVisible(adjustLimits);
      await tester.pumpAndSettle();
      await tester.tap(adjustLimits);
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(1), '99');
      await tester.enterText(fields.at(2), '5');
      await tester.tap(find.text('Save limits'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter values within the displayed ranges.'),
        findsOneWidget,
      );
      expect(repository.schedulerLimitUpdates, isEmpty);

      await tester.enterText(fields.at(1), '700');
      await tester.enterText(fields.at(2), '3');
      await tester.tap(find.text('Save limits'));
      await tester.pumpAndSettle();

      expect(repository.schedulerLimitUpdates, [
        [700 * 1024 * 1024, 3],
      ]);
    },
  );
}
