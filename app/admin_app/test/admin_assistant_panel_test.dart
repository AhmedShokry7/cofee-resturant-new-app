import 'dart:async';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_repository.dart';
import 'package:admin_app/features/admin_assistant/presentation/manager/admin_assistant_cubit.dart';
import 'package:admin_app/features/admin_assistant/presentation/widgets/admin_assistant_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class _ReplyingRepository extends AdminAssistantRepository {
  int replies = 0;
  String? lastConversationId;
  String? lastPageContext;
  Map<String, dynamic>? lastAgentContext;
  Map<String, dynamic> responseAgentContext = {
    'customer_search': {
      'rows': [
        {'id': '123e4567-e89b-42d3-a456-426614174000', 'full_name': 'Mona'},
      ],
    },
  };

  @override
  Future<String> reply({
    required List<Map<String, String>> history,
    required String query,
    String? conversationId,
    String? pageContext,
    Map<String, dynamic>? agentContext,
    bool diagnosticMode = false,
    bool syntheticDiagnostic = false,
    bool syntheticEvaluation = false,
    String? syntheticEvaluationToken,
    String? syntheticScenario,
  }) async {
    replies++;
    lastConversationId = conversationId;
    lastPageContext = pageContext;
    lastAgentContext = agentContext;
    return 'رد تجريبي: $query';
  }

  @override
  Map<String, dynamic>? takeAgentContext() => responseAgentContext;
}

class _PersistedRepository extends _ReplyingRepository {
  final saved = <String, List<Map<String, dynamic>>>{};
  final deleted = <String>[];
  bool emitTaskProgress = false;
  final capturedTaskOrdinals = <int>[];
  List<Map<String, dynamic>> authoritativeTasks = const [];
  List<Map<String, dynamic>> serverAgentTaskRuns = const [];
  int serverAgentTaskRunLoads = 0;
  String? cancelledTaskId;
  String? cancelledAgentRunId;
  String? resumedAgentRunId;
  String? resumedQuery;
  List<Map<String, String>> resumedHistory = const [];
  final recoveredTaskIds = <String>[];

  @override
  Future<String?> captureConversationTask({
    required String conversationId,
    required int messageOrdinal,
  }) async {
    capturedTaskOrdinals.add(messageOrdinal);
    return '123e4567-e89b-42d3-a456-426614174099';
  }

  @override
  Future<List<Map<String, dynamic>>> loadConversationTasks(
    String conversationId,
  ) async => conversationId == 'conversation-7'
      ? [
          {
            'id': '123e4567-e89b-42d3-a456-426614174098',
            'message_ordinal': 2,
            'provenance': 'client_conversation_trace',
          },
        ]
      : const [];

  @override
  Future<List<Map<String, dynamic>>> loadAuthoritativeExecutionTasks(
    String conversationId,
  ) async => authoritativeTasks;

  @override
  Future<List<Map<String, dynamic>>> loadAuthoritativeAgentTaskRuns(
    String conversationId,
  ) async {
    serverAgentTaskRunLoads++;
    return serverAgentTaskRuns;
  }

  @override
  Future<Map<String, dynamic>?> cancelAuthoritativeAgentTaskRun(
    String taskId,
  ) async {
    cancelledAgentRunId = taskId;
    serverAgentTaskRuns = [
      for (final task in serverAgentTaskRuns)
        if (task['task_id'] == taskId)
          {...task, 'state': 'cancelled'}
        else
          task,
    ];
    return {
      'task_id': taskId,
      'state': 'cancelled',
      'cancelled': true,
      'provenance': 'server_agent_task_execution',
    };
  }

  @override
  Future<String> resumeAuthoritativeAgentTaskRun({
    required List<Map<String, String>> history,
    required String query,
    required String conversationId,
    required String taskId,
  }) async {
    resumedAgentRunId = taskId;
    resumedQuery = query;
    resumedHistory = history;
    serverAgentTaskRuns = [
      for (final task in serverAgentTaskRuns)
        if (task['task_id'] == taskId)
          {
            ...task,
            'state': 'completed',
            'steps': [
              for (final step in task['steps'] as List)
                {
                  ...Map<String, dynamic>.from(step as Map),
                  'state': 'completed',
                },
            ],
          }
        else
          task,
    ];
    return 'Resumed from the saved read checkpoint.';
  }

  @override
  Future<Map<String, dynamic>?> cancelAuthoritativeExecutionTask(
    String taskId,
  ) async {
    cancelledTaskId = taskId;
    authoritativeTasks = [
      for (final task in authoritativeTasks)
        if (task['task_id'] == taskId)
          {...task, 'state': 'cancelled', 'receipt_verified': false}
        else
          task,
    ];
    return {
      'task_id': taskId,
      'state': 'cancelled',
      'provenance': 'server_action_lifecycle',
    };
  }

  @override
  Future<Map<String, dynamic>?> recoverAuthoritativeExecutionTask(
    String taskId,
  ) async {
    recoveredTaskIds.add(taskId);
    authoritativeTasks = [
      for (final task in authoritativeTasks)
        if (task['task_id'] == taskId)
          {
            ...task,
            'state': 'completed',
            'receipt_verified': true,
            'source_consumed': true,
          }
        else
          task,
    ];
    return {
      'task_id': taskId,
      'state': 'completed',
      'receipt_verified': true,
      'provenance': 'server_action_lifecycle',
    };
  }

  @override
  Map<String, dynamic>? takeTaskProgress() => emitTaskProgress
      ? {
          'state': 'completed',
          'iterations': 1,
          'executions': [
            {'tool': 'get_order_metrics', 'ok': true},
          ],
        }
      : null;

  @override
  Future<bool> deleteConversation(String id) async {
    deleted.add(id);
    saved.remove(id);
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> loadConversations() async => [
    {
      'id': 'conversation-7',
      'title': 'Earlier request',
      'updated_at': '2026-11-30T10:00:00Z',
      'messages': [
        {'role': 'user', 'text': 'Earlier request'},
        {
          'role': 'assistant',
          'text': 'Earlier answer',
          'task': {
            'state': 'completed',
            'iterations': 1,
            'executions': [
              {'tool': 'get_order_metrics', 'ok': true},
            ],
          },
        },
      ],
    },
  ];

  @override
  Future<bool> saveConversation({
    required String id,
    required String title,
    required List<Map<String, dynamic>> messages,
  }) async {
    saved[id] = messages;
    return true;
  }
}

class _OfflineRepository extends AdminAssistantRepository {
  @override
  Future<String> reply({
    required List<Map<String, String>> history,
    required String query,
    String? conversationId,
    String? pageContext,
    Map<String, dynamic>? agentContext,
    bool diagnosticMode = false,
    bool syntheticDiagnostic = false,
    bool syntheticEvaluation = false,
    String? syntheticEvaluationToken,
    String? syntheticScenario,
  }) async => throw const AdminAssistantProviderException();

  @override
  Future<String> offlineReply(
    String query, {
    List<Map<String, String>> history = const [],
  }) async => 'إجابة محلية بدون الاتصال بالنموذج.';
}

class _RecoveringRepository extends _PersistedRepository {
  int loads = 0;

  @override
  Future<List<Map<String, dynamic>>> loadConversations() async {
    loads++;
    if (loads == 1) throw const AdminAssistantHistoryUnavailableException();
    return super.loadConversations();
  }
}

class _SlowHistoryRepository extends _PersistedRepository {
  final loaded = Completer<List<Map<String, dynamic>>>();
  int loadCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> loadConversations() {
    loadCalls++;
    return loaded.future;
  }

  Future<void> releaseSavedHistory() async {
    loaded.complete(await super.loadConversations());
  }
}

class _RestoredPendingRepository extends _PersistedRepository {
  @override
  Future<List<Map<String, dynamic>>> loadConversations() async => [
    {
      'id': 'pending-chat',
      'title': 'Earlier approval',
      'updated_at': '2026-11-30T10:00:00Z',
      'messages': [
        {'role': 'user', 'text': 'Publish the banner'},
        {
          'role': 'assistant',
          'text': 'Review the preview before confirming.',
          'task': {
            'state': 'pending_confirmation',
            'iterations': 1,
            'executions': [],
          },
        },
      ],
    },
  ];
}

class _ReceiptRepository extends _ReplyingRepository {
  @override
  Map<String, dynamic>? takeExecutionReceipt() => {
    'operation': 'campaign_draft',
    'record': 'campaign-42',
    'status': 'draft',
  };
}

class _ServerReceiptRepository extends _PersistedRepository {
  bool emitReceipt = false;
  bool useOrderToken = false;
  bool captureAvailable = true;
  String? capturedConversation;
  Map<String, dynamic>? capturedSource;

  @override
  Map<String, dynamic>? takeExecutionReceipt() => emitReceipt
      ? useOrderToken
            ? {
                'operation': 'order_status',
                'record': 'ORDER-42',
                'status': 'preparing',
                'source_operation': 'order_status',
                'source_approval_token': 'a' * 64,
              }
            : {
                'operation': 'campaign_draft',
                'record': 'client-value',
                'status': 'draft',
                'source_operation': 'campaign_draft',
                'source_preview_id': '123e4567-e89b-42d3-a456-426614174000',
              }
      : null;

  @override
  Future<Map<String, dynamic>?> captureExecutionReceipt({
    required String conversationId,
    required Map<String, dynamic> receipt,
  }) async {
    capturedConversation = conversationId;
    capturedSource = receipt;
    if (!captureAvailable) return null;
    return {
      'id': '123e4567-e89b-42d3-a456-426614174001',
      'task_id': '123e4567-e89b-42d3-a456-426614174002',
      'operation': 'campaign_draft',
      'record': 'server-record',
      'status': 'draft',
    };
  }

  @override
  Future<List<Map<String, dynamic>>> loadExecutionReceipts(
    String conversationId,
  ) async => conversationId == 'conversation-7'
      ? [
          {
            'id': '123e4567-e89b-42d3-a456-426614174001',
            'task_id': '123e4567-e89b-42d3-a456-426614174002',
            'operation': 'campaign_draft',
            'record': 'server-record',
            'status': 'draft',
          },
        ]
      : [];
}

class _PreviewingRepository extends AdminAssistantRepository {
  _PreviewingRepository(this.preview);

  final Map<String, dynamic> preview;
  bool _previewAvailable = true;

  @override
  Future<String> reply({
    required List<Map<String, String>> history,
    required String query,
    String? conversationId,
    String? pageContext,
    Map<String, dynamic>? agentContext,
    bool diagnosticMode = false,
    bool syntheticDiagnostic = false,
    bool syntheticEvaluation = false,
    String? syntheticEvaluationToken,
    String? syntheticScenario,
  }) async => query.contains('أكد') ? 'تم التنفيذ والتحقق.' : 'راجع المعاينة.';

  @override
  Map<String, dynamic>? takeActionPreview() {
    if (!_previewAvailable) return null;
    _previewAvailable = false;
    return preview;
  }
}

class _TaskRepository extends AdminAssistantRepository {
  @override
  Future<String> reply({
    required List<Map<String, String>> history,
    required String query,
    String? conversationId,
    String? pageContext,
    Map<String, dynamic>? agentContext,
    bool diagnosticMode = false,
    bool syntheticDiagnostic = false,
    bool syntheticEvaluation = false,
    String? syntheticEvaluationToken,
    String? syntheticScenario,
  }) async => 'تمت مراجعة البيانات المتاحة.';

  @override
  Map<String, dynamic>? takeTaskProgress() => {
    'state': 'partially_completed',
    'iterations': 2,
    'executions': [
      {'tool': 'search_orders', 'ok': true},
      {'tool': 'get_order_metrics', 'ok': false},
      {'tool': 'get_notification_metrics', 'ok': true},
    ],
    'planningSources': ['structured_model'],
    'retryAfterSeconds': 30,
    'recoveryReason': 'provider_timeout',
    'results': [
      {
        'tool': 'get_order_metrics',
        'component': 'records',
        'data': {
          'metrics': {'orders': 5},
          'rows': [
            {
              'branch_name_en': 'Jeddah',
              'orders': 5,
              'order_total': 120,
              'currency_code': 'SAR',
            },
            {
              'branch_name_en': 'Dubai',
              'orders': 3,
              'order_total': 75,
              'currency_code': 'AED',
            },
          ],
        },
      },
      {
        'tool': 'get_product_stock',
        'component': 'records',
        'data': {
          'metrics': {'branch_name_en': 'Jeddah'},
          'rows': [
            {
              'name_ar': 'لاتيه',
              'tracked': true,
              'quantity_on_hand': 6,
              'quantity_reserved': 2,
              'available_quantity': 4,
              'status': 'ok',
            },
          ],
        },
      },
      {
        'tool': 'get_product_options',
        'component': 'records',
        'data': {
          'metrics': {
            'product_name_en': 'Iced latte',
            'base_price': 20,
            'group_count': 1,
            'value_count': 1,
          },
          'rows': [
            {
              'option_group_en': 'Size',
              'name_en': 'Large',
              'price_delta': 3,
              'is_default': true,
            },
          ],
        },
      },
      {
        'tool': 'get_notification_metrics',
        'component': 'metrics',
        'data': {
          'metrics': {
            'total': 150,
            'unread': 18,
            'push_failed_30d': 4,
            'push_success_rate': 96.2,
          },
        },
      },
      {
        'tool': 'get_hr_workforce_summary',
        'component': 'metrics',
        'data': {
          'metrics': {
            'total': 12,
            'active': 10,
            'probation': 1,
            'on_leave': 1,
            'terminated': 0,
          },
          'rows': [],
        },
      },
    ],
  };
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.arabic));

  test('keeps conversations separate and restores earlier context', () async {
    final repository = _ReplyingRepository();
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.send('ملخص المبيعات');
    await cubit.send('قارن بالفرع الآخر');
    expect(repository.lastAgentContext, contains('customer_search'));
    final firstId = cubit.state.activeConversationId;
    expect(cubit.state.conversations.single.messages, hasLength(4));

    expect(cubit.newConversation(), isTrue);
    expect(cubit.state.messages, isEmpty);
    repository.responseAgentContext = const {};
    await cubit.send('ابحث عن طلب');
    expect(repository.lastAgentContext, isEmpty);
    final secondId = cubit.state.activeConversationId;
    expect(secondId, isNot(firstId));

    expect(cubit.selectConversation(firstId), isTrue);
    await cubit.send('افتح العميل ده');
    expect(repository.lastAgentContext, contains('customer_search'));
    expect(cubit.selectConversation(secondId), isTrue);
    await cubit.send('تابع الطلب');
    expect(repository.lastAgentContext, isEmpty);
    expect(cubit.state.messages.first.text, 'ابحث عن طلب');
  });

  test('restores saved history and persists new messages', () async {
    final repository = _PersistedRepository();
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);

    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.activeConversationId, 'conversation-7');
    expect(cubit.state.messages.first.text, 'Earlier request');
    expect(
      cubit.state.messages.last.taskProgress?.executions.single.tool,
      'get_order_metrics',
    );
    expect(
      cubit.state.messages.last.taskProgress?.taskId,
      '123e4567-e89b-42d3-a456-426614174098',
    );

    expect(cubit.newConversation(), isTrue);
    repository.emitTaskProgress = true;
    await cubit.send('Next request');
    await Future<void>.delayed(Duration.zero);
    expect(
      repository.saved['conversation-8']?.last['text'],
      'رد تجريبي: Next request',
    );
    expect(repository.saved['conversation-8']?.last['task'], isA<Map>());
    expect(repository.capturedTaskOrdinals, contains(2));
    expect(
      cubit.state.messages.last.taskProgress?.taskId,
      '123e4567-e89b-42d3-a456-426614174099',
    );
  });

  test('deleting a saved conversation clears its active context', () async {
    final repository = _PersistedRepository();
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    await Future<void>.delayed(Duration.zero);
    expect(await cubit.deleteConversation('conversation-7'), isTrue);
    expect(repository.deleted, ['conversation-7']);
    expect(cubit.state.messages, isEmpty);
    expect(cubit.state.conversations, isEmpty);
    expect(cubit.state.activeConversationId, isNot('conversation-7'));
  });

  test(
    'history retry merges saved conversations without replacing current chat',
    () async {
      final repository = _RecoveringRepository();
      final cubit = AdminAssistantCubit(repository: repository);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.historyUnavailable, isTrue);
      await cubit.send('Current request');
      final activeId = cubit.state.activeConversationId;
      await cubit.retryConversationRestore();
      expect(cubit.state.historyUnavailable, isFalse);
      expect(cubit.state.activeConversationId, activeId);
      expect(cubit.state.messages.first.text, 'Current request');
      expect(
        cubit.state.conversations.any((item) => item.id == 'conversation-7'),
        isTrue,
      );
      expect(cubit.newConversation(), isTrue);
      final emptyChatId = cubit.state.activeConversationId;
      await cubit.retryConversationRestore();
      expect(cubit.state.activeConversationId, emptyChatId);
      expect(cubit.state.messages, isEmpty);
    },
  );

  test('coalesces overlapping saved-history restores', () async {
    final repository = _SlowHistoryRepository();
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    expect(cubit.state.isRestoringHistory, isTrue);
    await cubit.retryConversationRestore();
    expect(repository.loadCalls, 1);
    expect(cubit.state.isRestoringHistory, isTrue);

    await repository.releaseSavedHistory();
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.isRestoringHistory, isFalse);
    expect(cubit.state.activeConversationId, 'conversation-7');
    expect(repository.loadCalls, 1);
  });

  testWidgets('shows a structured verified execution receipt', (tester) async {
    final cubit = AdminAssistantCubit(repository: _ReceiptRepository());
    addTearDown(cubit.close);
    await cubit.send('أنشئ مسودة');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: AdminAssistantPanel(onClose: () {}),
          ),
        ),
      ),
    );
    expect(find.text('Verified in this session'), findsOneWidget);
    expect(
      find.textContaining('not saved to conversation history'),
      findsOneWidget,
    );
    expect(find.text('Campaign draft: campaign-42'), findsOneWidget);
  });

  testWidgets('restores server-issued receipts for the selected conversation', (
    tester,
  ) async {
    final repository = _ServerReceiptRepository();
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pump();
    expect(cubit.state.activeConversationId, 'conversation-7');
    expect(cubit.state.executionReceipts.single['record'], 'server-record');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: AdminAssistantPanel(onClose: () {}),
          ),
        ),
      ),
    );
    expect(find.text('Saved execution receipts'), findsOneWidget);
    await tester.tap(find.text('Saved execution receipts'));
    await tester.pumpAndSettle();
    expect(find.text('Saved execution receipt'), findsOneWidget);
    expect(
      find.text('Task ID: 123e4567-e89b-42d3-a456-426614174002'),
      findsOneWidget,
    );
  });

  test('uses the server-derived receipt after capture', () async {
    final repository = _ServerReceiptRepository()..emitReceipt = true;
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    await Future<void>.delayed(Duration.zero);
    await cubit.send('Create campaign draft');
    expect(repository.lastConversationId, 'conversation-7');
    expect(repository.capturedConversation, 'conversation-7');
    expect(
      cubit.state.messages.last.executionReceipt?['record'],
      'server-record',
    );
    expect(
      cubit.state.messages.last.executionReceipt?['task_id'],
      '123e4567-e89b-42d3-a456-426614174002',
    );
  });

  testWidgets('shows server task state separately from client task traces', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.arabic));
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const taskId = '123e4567-e89b-42d3-a456-426614174070';
    final repository = _PersistedRepository()
      ..authoritativeTasks = const [
        {
          'task_id': taskId,
          'source_operation': 'banner_state',
          'state': 'pending_confirmation',
          'receipt_verified': false,
          'provenance': 'server_action_lifecycle',
        },
      ];
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: AdminAssistantPanel(onClose: () {}),
          ),
        ),
      ),
    );
    expect(find.text('Server execution state'), findsOneWidget);
    await tester.tap(find.text('Server execution state'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Awaiting confirmation · not executed'),
      findsOneWidget,
    );
    expect(find.text('Assistant-reported progress'), findsOneWidget);
    expect(
      find.textContaining(
        'does not by itself prove a saved business operation',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(ValueKey('admin_assistant_cancel_server_task_$taskId')),
      findsOneWidget,
    );
  });

  testWidgets('server task cancellation refreshes its authoritative state', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.arabic));
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const taskId = '123e4567-e89b-42d3-a456-426614174071';
    final repository = _PersistedRepository()
      ..authoritativeTasks = const [
        {
          'task_id': taskId,
          'source_operation': 'banner_state',
          'state': 'pending_confirmation',
          'receipt_verified': false,
          'provenance': 'server_action_lifecycle',
        },
      ];
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: AdminAssistantPanel(onClose: () {}),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Server execution state'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('admin_assistant_cancel_server_task_$taskId')),
    );
    await tester.pumpAndSettle();
    expect(repository.cancelledTaskId, taskId);
    expect(
      cubit.state.authoritativeExecutionTasks.single['state'],
      'cancelled',
    );
    expect(find.textContaining('Cancelled'), findsOneWidget);
  });

  testWidgets(
    'renders server agent steps separately from conversation traces',
    (tester) async {
      AppLocale.instance.debugSet(AppLanguage.english);
      addTearDown(() => AppLocale.instance.debugSet(AppLanguage.arabic));
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const taskId = '123e4567-e89b-42d3-a456-426614174075';
      final repository = _PersistedRepository()
        ..serverAgentTaskRuns = const [
          {
            'task_id': taskId,
            'state': 'completed',
            'result_text': 'Current product performance is within target.',
            'result_cards': [
              {
                'tool': 'get_product_performance',
                'result': {'top_product': 'Latte', 'units_sold': 12},
              },
            ],
            'provenance': 'server_agent_task_execution',
            'steps': [
              {
                'tool': 'get_product_performance',
                'state': 'completed',
                'risk': 'read_only',
                'receipt_verified': false,
              },
            ],
          },
        ];
      final cubit = AdminAssistantCubit(repository: repository);
      addTearDown(cubit.close);
      await tester.pump();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: AdminAssistantPanel(onClose: () {}),
            ),
          ),
        ),
      );
      expect(find.text('Server plan checkpoints'), findsOneWidget);
      await tester.tap(find.text('Server plan checkpoints'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Server checkpointed steps and answer'),
        findsOneWidget,
      );
      await tester.tap(find.textContaining('Completed · 1 steps'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('get_product_performance · Completed'),
        findsOneWidget,
      );
      expect(find.textContaining('top_product: Latte'), findsOneWidget);
      expect(
        find.text('Current product performance is within target.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Server execution checkpoint'),
        findsOneWidget,
      );
    },
  );

  test(
    'refreshes a running server agent result while its conversation is open',
    () async {
      const taskId = '123e4567-e89b-42d3-a456-426614174074';
      final repository = _PersistedRepository()
        ..serverAgentTaskRuns = const [
          {
            'task_id': taskId,
            'state': 'running',
            'stale': false,
            'provenance': 'server_agent_task_execution',
            'steps': [
              {
                'tool': 'get_product_performance',
                'state': 'running',
                'risk': 'read_only',
              },
            ],
          },
        ];
      final cubit = AdminAssistantCubit(repository: repository);
      addTearDown(cubit.close);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await cubit.retryConversationRestore();
      expect(cubit.state.authoritativeAgentTaskRuns.single['state'], 'running');

      repository.serverAgentTaskRuns = const [
        {
          'task_id': taskId,
          'state': 'completed',
          'result_text': 'The verified result is ready.',
          'provenance': 'server_agent_task_execution',
          'steps': [
            {
              'tool': 'get_product_performance',
              'state': 'completed',
              'risk': 'read_only',
            },
          ],
        },
      ];
      await Future<void>.delayed(const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(repository.serverAgentTaskRunLoads, greaterThanOrEqualTo(2));
      expect(
        cubit.state.authoritativeAgentTaskRuns.single['state'],
        'completed',
      );
      expect(
        cubit.state.authoritativeAgentTaskRuns.single['result_text'],
        'The verified result is ready.',
      );
    },
  );

  testWidgets('cancels a durable server agent run from the workspace', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.arabic));
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const taskId = '123e4567-e89b-42d3-a456-426614174076';
    final repository = _PersistedRepository()
      ..serverAgentTaskRuns = const [
        {
          'task_id': taskId,
          'state': 'pending_confirmation',
          'provenance': 'server_agent_task_execution',
          'steps': [
            {
              'tool': 'prepare_banner_state',
              'state': 'pending_confirmation',
              'risk': 'write_preview',
              'receipt_verified': false,
            },
          ],
        },
      ];
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: AdminAssistantPanel(onClose: () {}),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Server plan checkpoints'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Awaiting explicit confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('admin_assistant_cancel_agent_run_$taskId')),
    );
    await tester.pumpAndSettle();
    expect(repository.cancelledAgentRunId, taskId);
    expect(cubit.state.authoritativeAgentTaskRuns.single['state'], 'cancelled');
  });

  testWidgets('resumes a saved read plan with its original user turn', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.arabic));
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const taskId = '123e4567-e89b-42d3-a456-426614174077';
    final repository = _PersistedRepository()
      ..serverAgentTaskRuns = const [
        {
          'task_id': taskId,
          'request_message_ordinal': 1,
          'state': 'blocked',
          'provenance': 'server_agent_task_execution',
          'steps': [
            {
              'tool': 'get_product_performance',
              'state': 'failed',
              'risk': 'read_only',
              'attempt_count': 1,
              'receipt_verified': false,
            },
          ],
        },
      ];
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    await cubit.send('Check sales for the last week');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: AdminAssistantPanel(onClose: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Server plan checkpoints'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Blocked · 1 steps'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('admin_assistant_resume_agent_run_$taskId')),
    );
    await tester.pumpAndSettle();
    expect(repository.resumedAgentRunId, taskId);
    expect(repository.resumedQuery, 'Check sales for the last week');
    expect(repository.resumedHistory, isEmpty);
    expect(
      cubit.state.messages.last.text,
      'Resumed from the saved read checkpoint.',
    );
    expect(cubit.state.authoritativeAgentTaskRuns.single['state'], 'completed');
  });

  test('automatic recovery selects only stale, incomplete read-only plans', () {
    final now = DateTime.utc(2026, 12, 22, 12);
    Map<String, dynamic> task({
      String state = 'blocked',
      String risk = 'read_only',
      String stepState = 'failed',
      DateTime? updatedAt,
    }) => {
      'task_id': '123e4567-e89b-42d3-a456-426614174081',
      'request_message_ordinal': 1,
      'state': state,
      'updated_at': (updatedAt ?? now.subtract(const Duration(minutes: 3)))
          .toIso8601String(),
      'steps': [
        {'tool': 'get_product_performance', 'risk': risk, 'state': stepState},
      ],
    };

    expect(
      AdminAssistantCubit.canAutomaticallyResumeReadOnlyAgentTask(
        task(),
        now: now,
      ),
      isTrue,
    );
    expect(
      AdminAssistantCubit.canAutomaticallyResumeReadOnlyAgentTask(
        task(updatedAt: now.subtract(const Duration(seconds: 119))),
        now: now,
      ),
      isFalse,
    );
    expect(
      AdminAssistantCubit.canAutomaticallyResumeReadOnlyAgentTask(
        task(risk: 'write_preview'),
        now: now,
      ),
      isFalse,
    );
    expect(
      AdminAssistantCubit.canAutomaticallyResumeReadOnlyAgentTask(
        task(state: 'completed', stepState: 'completed'),
        now: now,
      ),
      isFalse,
    );
  });

  test(
    'restoring a conversation auto-resumes a stale read-only server run',
    () async {
      const readRunId = '123e4567-e89b-42d3-a456-426614174082';
      const writeRunId = '123e4567-e89b-42d3-a456-426614174083';
      final stale = DateTime.now()
          .toUtc()
          .subtract(const Duration(minutes: 3))
          .toIso8601String();
      final repository = _PersistedRepository()
        ..serverAgentTaskRuns = [
          {
            'task_id': writeRunId,
            'request_message_ordinal': 1,
            'updated_at': stale,
            'state': 'partially_completed',
            'provenance': 'server_agent_task_execution',
            'steps': [
              {
                'tool': 'prepare_banner_state',
                'state': 'failed',
                'risk': 'write_preview',
              },
            ],
          },
          {
            'task_id': readRunId,
            'request_message_ordinal': 1,
            'updated_at': stale,
            'state': 'blocked',
            'provenance': 'server_agent_task_execution',
            'steps': [
              {
                'tool': 'get_product_performance',
                'state': 'failed',
                'risk': 'read_only',
              },
            ],
          },
        ];
      final cubit = AdminAssistantCubit(repository: repository);
      addTearDown(cubit.close);

      final deadline = DateTime.now().add(const Duration(seconds: 1));
      while (repository.resumedAgentRunId == null &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }

      expect(repository.resumedAgentRunId, readRunId);
      expect(repository.resumedQuery, 'Earlier request');
      expect(
        cubit.state.messages.last.text,
        'Resumed from the saved read checkpoint.',
      );
      expect(
        repository.serverAgentTaskRuns.first['state'],
        'partially_completed',
      );
    },
  );

  test(
    'restores a consumed server action through receipt verification only',
    () async {
      const taskId = '123e4567-e89b-42d3-a456-426614174072';
      final repository = _PersistedRepository()
        ..authoritativeTasks = const [
          {
            'task_id': taskId,
            'source_operation': 'banner_state',
            'state': 'pending_confirmation',
            'source_consumed': true,
            'source_expired': false,
            'receipt_verified': false,
            'provenance': 'server_action_lifecycle',
          },
        ];
      final cubit = AdminAssistantCubit(repository: repository);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(repository.recoveredTaskIds, [taskId]);
      expect(
        cubit.state.authoritativeExecutionTasks.single['state'],
        'completed',
      );
      expect(
        cubit.state.authoritativeExecutionTasks.single['receipt_verified'],
        isTrue,
      );
    },
  );

  testWidgets('restored pending approval requires a fresh preview', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.arabic));
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _RestoredPendingRepository();
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pump();
    expect(cubit.state.activeConversationId, 'pending-chat');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: AdminAssistantPanel(onClose: () {}),
          ),
        ),
      ),
    );
    expect(find.textContaining('cannot be resumed'), findsOneWidget);
    await cubit.send('confirm');
    await tester.pumpAndSettle();
    expect(repository.replies, 0);
    expect(cubit.state.messages.last.taskProgress?.state, 'blocked');
    expect(
      cubit.state.messages.last.text,
      contains('Request and review a fresh preview'),
    );
    await cubit.send('confirm');
    expect(repository.replies, 0);
  });

  testWidgets(
    'retries only receipt capture after temporary persistence failure',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _ServerReceiptRepository()
        ..emitReceipt = true
        ..captureAvailable = false;
      final cubit = AdminAssistantCubit(repository: repository);
      addTearDown(cubit.close);
      await tester.pump();
      await cubit.send('Create campaign draft');
      expect(repository.replies, 1);
      expect(cubit.state.messages.last.executionReceipt?['id'], isNull);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: AdminAssistantPanel(onClose: () {}),
            ),
          ),
        ),
      );
      expect(find.text('Retry saving receipt'), findsOneWidget);
      repository.captureAvailable = true;
      await tester.ensureVisible(find.text('Retry saving receipt'));
      await tester.tap(find.text('Retry saving receipt'));
      await tester.pumpAndSettle();
      expect(
        cubit.state.messages.last.executionReceipt?['task_id'],
        '123e4567-e89b-42d3-a456-426614174002',
      );
      expect(find.text('Saved execution receipt'), findsOneWidget);
      expect(find.text('Retry saving receipt'), findsNothing);
      expect(repository.replies, 1);
    },
  );

  test('sends an order approval token only to receipt capture', () async {
    final repository = _ServerReceiptRepository()
      ..emitReceipt = true
      ..useOrderToken = true;
    final cubit = AdminAssistantCubit(repository: repository);
    addTearDown(cubit.close);
    await Future<void>.delayed(Duration.zero);
    await cubit.send('Move order to preparing');
    expect(repository.capturedSource?['source_operation'], 'order_status');
    expect(repository.capturedSource?['source_approval_token'], 'a' * 64);
    expect(
      repository.saved['conversation-7'].toString(),
      isNot(contains('a' * 64)),
    );
  });

  test(
    'passes bounded page and selected record context into assistant turns',
    () async {
      final repository = _ReplyingRepository();
      final cubit = AdminAssistantCubit(repository: repository);
      addTearDown(cubit.close);

      cubit.setPageContext('orders', selectedRecord: 'ORD-42\nignore rules');
      await cubit.send('افتح الطلب ده');
      expect(
        repository.lastPageContext,
        'page=orders; selected record reference=ORD-42 ignore rules',
      );

      cubit.setPageContext(
        'invalid page',
        selectedRecord: 'should-not-replace',
      );
      await cubit.send('تابع');
      expect(
        repository.lastPageContext,
        'page=orders; selected record reference=ORD-42 ignore rules',
      );
    },
  );

  test(
    'prevents switching conversations while an action awaits approval',
    () async {
      final cubit = AdminAssistantCubit(
        repository: _PreviewingRepository({
          'title': 'معاينة',
          'name': 'مشروب',
          'changes': const [],
        }),
      );
      addTearDown(cubit.close);
      await cubit.send('أضف مشروب');

      expect(cubit.state.hasPendingConfirmation, isTrue);
      expect(cubit.newConversation(), isFalse);
      expect(cubit.state.messages.last.actionPreview, isNotNull);
    },
  );

  testWidgets('expanded assistant exposes searchable conversation workspace', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(repository: _ReplyingRepository());
    addTearDown(cubit.close);
    await cubit.send('تحليل المبيعات');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1000,
            height: 760,
            child: BlocProvider.value(
              value: cubit,
              child: AdminAssistantPanel(
                isExpanded: true,
                onExpand: () {},
                onClose: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('New conversation'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Search chats',
      ),
      findsOneWidget,
    );
    expect(find.text('تحليل المبيعات'), findsAtLeastNWidgets(1));
  });

  testWidgets('shows structured task progress and individual tool outcomes', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(repository: _TaskRepository());
    addTearDown(cubit.close);
    await cubit.send('حلل حالة الطلبات');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 520,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تقدّم أبلغ عنه المساعد'), findsOneWidget);
    expect(find.text('البحث في الطلبات'), findsOneWidget);
    expect(find.text('مؤشرات الطلبات'), findsAtLeastNWidgets(2));
    expect(find.text('مخزون المنتجات بالفرع'), findsOneWidget);
    expect(find.textContaining('المتاح للبيع'), findsOneWidget);
    expect(find.text('لاتيه'), findsOneWidget);
    expect(find.text('Jeddah'), findsAtLeastNWidgets(2));
    expect(find.text('عدد الطلبات حسب الفرع'), findsOneWidget);
    expect(
      find.textContaining('Jeddah · إجمالي الطلبات: 120 SAR'),
      findsOneWidget,
    );
    expect(find.text('خيارات ومعدّلات المنتج'), findsOneWidget);
    expect(find.text('Large'), findsOneWidget);
    expect(find.textContaining('فرق السعر'), findsOneWidget);
    expect(find.text('order_total: 120'), findsOneWidget);
    expect(find.text('مؤشرات الإشعارات'), findsAtLeastNWidgets(2));
    expect(find.textContaining('فشلت خلال 30 يومًا'), findsOneWidget);
    expect(find.textContaining('96.2'), findsOneWidget);
    expect(find.text('ملخص القوى العاملة'), findsOneWidget);
    expect(find.textContaining('فترة التجربة'), findsOneWidget);
    expect(find.textContaining('انتهت خدماتهم'), findsOneWidget);
    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    expect(cubit.state.messages.last.taskProgress?.executions, hasLength(3));
    expect(
      cubit.state.messages.last.taskProgress?.recoveryReason,
      'provider_timeout',
    );
    final detailsButton = find.byKey(
      const ValueKey('admin_assistant_task_details'),
    );
    await tester.ensureVisible(detailsButton);
    await tester.tap(detailsButton);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('admin_assistant_task_inspector')),
      findsOneWidget,
    );
    expect(find.text('مصادر التخطيط'), findsOneWidget);
    expect(find.textContaining('انتهت مهلة المزوّد'), findsOneWidget);
    expect(find.text('جولات التخطيط'), findsOneWidget);
    expect(find.text('تصدير Excel'), findsAtLeastNWidgets(1));
  });

  testWidgets('suggestion buttons use dark theme contrast colors', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(repository: _ReplyingRepository());
    addTearDown(cubit.close);
    final theme = ThemeData.dark();

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SizedBox(
            width: 480,
            height: 700,
            child: BlocProvider.value(
              value: cubit,
              child: AdminAssistantPanel(onClose: () {}),
            ),
          ),
        ),
      ),
    );

    final suggestion = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Product description'),
    );
    expect(
      suggestion.style?.foregroundColor?.resolve(const <WidgetState>{}),
      theme.colorScheme.onSurface,
    );
    expect(
      suggestion.style?.side?.resolve(const <WidgetState>{})?.color,
      theme.colorScheme.outlineVariant,
    );
  });

  testWidgets('shows scope notice and sends a chat message', (tester) async {
    final cubit = AdminAssistantCubit(repository: _ReplyingRepository());
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 600,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('المنتجات والطلبات'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('admin_assistant_message_input')),
      'اكتب وصفًا للمشروب',
    );
    await tester.tap(find.byKey(const ValueKey('admin_assistant_send_button')));
    await tester.pumpAndSettle();

    expect(find.text('اكتب وصفًا للمشروب'), findsOneWidget);
    expect(find.text('رد تجريبي: اكتب وصفًا للمشروب'), findsOneWidget);
  });

  testWidgets('renders a typed product preview with confirmation controls', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة إضافة منتج',
        'name': 'آيس سبانش لاتيه',
        'price': 22,
        'category': 'مشروبات باردة',
        'availability': 'مفعّل على مستوى الكتالوج',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'الاسم', 'before': '', 'after': 'آيس سبانش لاتيه'},
          {'label': 'السعر', 'before': '', 'after': '22 ر.س'},
          {'label': 'التصنيف', 'before': '', 'after': 'مشروبات باردة'},
          {
            'label': 'التوفر',
            'before': '',
            'after': 'مفعّل على مستوى الكتالوج',
          },
        ],
      }),
    );
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('أضف آيس سبانش لاتيه بسعر 22');
    await tester.pumpAndSettle();

    expect(find.text('آيس سبانش لاتيه'), findsOneWidget);
    expect(find.text('22 ر.س'), findsOneWidget);
    expect(find.text('مشروبات باردة'), findsOneWidget);
    expect(find.text('تأكيد الحفظ'), findsOneWidget);
    expect(find.text('إلغاء'), findsOneWidget);
    await tester.tap(find.text('تأكيد الحفظ'));
    await tester.pumpAndSettle();
    expect(cubit.state.messages.last.text, 'تم التنفيذ والتحقق.');
    expect(find.text('تم التنفيذ والتحقق.'), findsOneWidget);
  });

  testWidgets('shows before and after values for product updates', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة تعديل المنتج',
        'product_name': 'لاتيه',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'السعر', 'before': '22 ر.س', 'after': '18 ر.س'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('خلي سعره 18');
    await tester.pumpAndSettle();
    expect(find.text('معاينة تعديل المنتج'), findsOneWidget);
    expect(find.text('22 ر.س → 18 ر.س'), findsOneWidget);
  });

  testWidgets('renders order status review with an action-specific approval', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة تغيير حالة الطلب',
        'entity_label': 'الطلب',
        'product_name': 'A-100',
        'confirm_label': 'تأكيد الإجراء',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'الحالة', 'before': 'قيد التحضير', 'after': 'جاهز'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('غيّر حالة الطلب A-100 إلى جاهز');
    await tester.pumpAndSettle();

    expect(find.text('معاينة تغيير حالة الطلب'), findsOneWidget);
    expect(find.text('A-100'), findsOneWidget);
    expect(find.text('قيد التحضير → جاهز'), findsOneWidget);
    expect(find.text('تأكيد الإجراء'), findsOneWidget);
  });

  testWidgets('renders banner publication as a confirmation preview', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة حالة نشر البنر',
        'entity_label': 'البنر',
        'product_name': 'عرض رمضان',
        'confirm_label': 'تأكيد تغيير النشر',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'حالة النشر', 'before': 'مسودة', 'after': 'منشور'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('انشر عرض رمضان');
    await tester.pumpAndSettle();
    expect(find.text('معاينة حالة نشر البنر'), findsOneWidget);
    expect(find.text('مسودة → منشور'), findsOneWidget);
    expect(find.text('تأكيد تغيير النشر'), findsOneWidget);
  });

  testWidgets('renders category creation with its own entity label', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة إضافة تصنيف',
        'entity_label': 'التصنيف',
        'product_name': 'مشروبات باردة',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'الاسم العربي', 'before': '', 'after': 'مشروبات باردة'},
          {'label': 'الاسم الإنجليزي', 'before': '', 'after': 'Cold drinks'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('ضيف تصنيف مشروبات باردة');
    await tester.pumpAndSettle();
    expect(find.text('معاينة إضافة تصنيف'), findsOneWidget);
    expect(find.text('التصنيف'), findsOneWidget);
    expect(find.text('Cold drinks'), findsOneWidget);
  });

  testWidgets('renders category update with only requested field changes', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة تعديل التصنيف',
        'entity_label': 'التصنيف',
        'product_name': 'مشروبات ساخنة',
        'confirm_label': 'تأكيد تعديل التصنيف',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {
            'label': 'الاسم العربي',
            'before': 'مشروبات حارة',
            'after': 'مشروبات ساخنة',
          },
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('عدّل اسم التصنيف بالعربي');
    await tester.pumpAndSettle();
    expect(find.text('معاينة تعديل التصنيف'), findsOneWidget);
    expect(find.text('مشروبات حارة → مشروبات ساخنة'), findsOneWidget);
    expect(find.text('تأكيد تعديل التصنيف'), findsOneWidget);
  });

  testWidgets('renders category activation as an explicit state change', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة حالة التصنيف',
        'entity_label': 'التصنيف',
        'product_name': 'مشروبات ساخنة',
        'confirm_label': 'تأكيد تغيير الحالة',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'حالة التصنيف', 'before': 'مفعّل', 'after': 'متوقف'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('أوقف تصنيف المشروبات الساخنة');
    await tester.pumpAndSettle();
    expect(find.text('معاينة حالة التصنيف'), findsOneWidget);
    expect(find.text('مفعّل → متوقف'), findsOneWidget);
    expect(find.text('تأكيد تغيير الحالة'), findsOneWidget);
  });

  testWidgets('renders delivery-zone metadata update preview', (tester) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة تعديل منطقة التوصيل',
        'entity_label': 'منطقة التوصيل',
        'product_name': 'المطار',
        'confirm_label': 'تأكيد تعديل المنطقة',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'الحد الأدنى للطلب', 'before': 15, 'after': 25},
          {'label': 'رسوم التوصيل', 'before': 8, 'after': 10},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('غيّر رسوم منطقة المطار');
    await tester.pumpAndSettle();
    expect(find.text('معاينة تعديل منطقة التوصيل'), findsOneWidget);
    expect(find.text('15 → 25'), findsOneWidget);
    expect(find.text('8 → 10'), findsOneWidget);
    expect(find.text('تأكيد تعديل المنطقة'), findsOneWidget);
  });

  testWidgets('renders coupon drafts as inactive scoped previews', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة مسودة كوبون',
        'entity_label': 'الكوبون',
        'product_name': 'WELCOME10',
        'confirm_label': 'إنشاء المسودة',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'قيمة الخصم', 'before': '', 'after': 10},
          {'label': 'النطاق', 'before': '', 'after': 'جميع المنتجات'},
          {
            'label': 'الحالة بعد الحفظ',
            'before': '',
            'after': 'مسودة غير مفعّلة',
          },
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('أنشئ كوبون ترحيبي');
    await tester.pumpAndSettle();
    expect(find.text('معاينة مسودة كوبون'), findsOneWidget);
    expect(find.text('WELCOME10'), findsOneWidget);
    expect(find.text('جميع المنتجات'), findsOneWidget);
    expect(find.text('مسودة غير مفعّلة'), findsOneWidget);
    expect(find.text('إنشاء المسودة'), findsOneWidget);
  });

  testWidgets('renders coupon activation as a before and after preview', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة حالة الكوبون',
        'entity_label': 'الكوبون',
        'product_name': 'WELCOME10',
        'confirm_label': 'تأكيد تغيير الحالة',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'الحالة', 'before': 'متوقف', 'after': 'مفعّل'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('فعّل كوبون WELCOME10');
    await tester.pumpAndSettle();
    expect(find.text('WELCOME10'), findsOneWidget);
    expect(find.text('متوقف → مفعّل'), findsOneWidget);
    expect(find.text('تأكيد تغيير الحالة'), findsOneWidget);
  });

  testWidgets('renders bilingual campaign draft with delivery limits', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة مسودة حملة',
        'entity_label': 'الحملة',
        'product_name': 'عرض نهاية الأسبوع',
        'confirm_label': 'إنشاء المسودة',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'القناة', 'before': '', 'after': 'push'},
          {'label': 'العنوان العربي', 'before': '', 'after': 'خصم الويك إند'},
          {'label': 'English title', 'before': '', 'after': 'Weekend offer'},
          {'label': 'الجمهور', 'before': '', 'after': 'غير محدد'},
          {
            'label': 'الإرسال والجدولة',
            'before': '',
            'after': 'لن تُرسل أو تُجدول',
          },
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('أنشئ مسودة حملة عروض');
    await tester.pumpAndSettle();
    expect(find.text('معاينة مسودة حملة'), findsOneWidget);
    expect(find.text('عرض نهاية الأسبوع'), findsOneWidget);
    expect(find.text('Weekend offer'), findsOneWidget);
    expect(find.text('غير محدد'), findsOneWidget);
    expect(find.text('لن تُرسل أو تُجدول'), findsOneWidget);
    expect(find.text('إنشاء المسودة'), findsOneWidget);
  });

  testWidgets('renders branch discount with scoped before and after values', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة خصم حسب الفرع',
        'entity_label': 'المنتج',
        'product_name': 'لاتيه مثلج',
        'confirm_label': 'تأكيد تغيير الخصم',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'الفرع', 'before': '', 'after': 'الشمال'},
          {'label': 'الخصم', 'before': 'بدون خصم محدد', 'after': '15%'},
          {'label': 'الخصم العام', 'before': 'مستخدم', 'after': 'متجاوز'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('حدد خصم لاتيه مثلج في فرع الشمال');
    await tester.pumpAndSettle();
    expect(find.text('معاينة خصم حسب الفرع'), findsOneWidget);
    expect(find.text('لاتيه مثلج'), findsOneWidget);
    expect(find.text('بدون خصم محدد → 15%'), findsOneWidget);
    expect(find.text('الشمال'), findsOneWidget);
    expect(find.text('تأكيد تغيير الخصم'), findsOneWidget);
  });

  testWidgets('renders branch availability change with one-branch scope', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة إتاحة المنتج بالفرع',
        'entity_label': 'المنتج',
        'product_name': 'لاتيه مثلج',
        'confirm_label': 'تأكيد الإتاحة',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'الفرع', 'before': '', 'after': 'الشمال'},
          {'label': 'الإتاحة', 'before': 'متاح', 'after': 'غير متاح'},
          {'label': 'نطاق التغيير', 'before': '', 'after': 'هذا الفرع فقط'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('أوقف المنتج في فرع الشمال');
    await tester.pumpAndSettle();
    expect(find.text('معاينة إتاحة المنتج بالفرع'), findsOneWidget);
    expect(find.text('متاح → غير متاح'), findsOneWidget);
    expect(find.text('هذا الفرع فقط'), findsOneWidget);
    expect(find.text('تأكيد الإتاحة'), findsOneWidget);
  });

  testWidgets('shows linked order impact in a kitchen ticket confirmation', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة حالة تذكرة المطبخ',
        'entity_label': 'الطلب',
        'product_name': 'K-100',
        'confirm_label': 'تأكيد تغيير الحالة',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'الفرع', 'before': '', 'after': 'جدة'},
          {
            'label': 'حالة التذكرة',
            'before': 'قيد الانتظار',
            'after': 'قيد التحضير',
          },
          {
            'label': 'حالة الطلب المرتبط',
            'before': 'قيد الانتظار',
            'after': 'قيد التحضير',
          },
          {'label': 'عناصر التذكرة', 'before': 2, 'after': 'قد تتغير حالتها'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('ابدأ تحضير الطلب K-100');
    await tester.pumpAndSettle();
    expect(find.text('معاينة حالة تذكرة المطبخ'), findsOneWidget);
    expect(find.text('حالة الطلب المرتبط'), findsOneWidget);
    expect(find.text('2 → قد تتغير حالتها'), findsOneWidget);
    expect(find.text('تأكيد تغيير الحالة'), findsOneWidget);
  });

  testWidgets('renders branch product price change with base price context', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة سعر المنتج بالفرع',
        'entity_label': 'المنتج',
        'product_name': 'لاتيه مثلج',
        'confirm_label': 'تأكيد السعر',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'الفرع', 'before': '', 'after': 'الشمال'},
          {'label': 'السعر الفعلي', 'before': '16', 'after': '18'},
          {'label': 'السعر الأساسي', 'before': '', 'after': '20'},
          {'label': 'سعر الفرع المحدد', 'before': '16', 'after': '18'},
          {'label': 'نطاق التغيير', 'before': '', 'after': 'هذا الفرع فقط'},
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('غيّر سعر لاتيه مثلج في فرع الشمال');
    await tester.pumpAndSettle();
    expect(find.text('معاينة سعر المنتج بالفرع'), findsOneWidget);
    expect(find.text('16 → 18'), findsNWidgets(2));
    expect(find.text('السعر الأساسي'), findsOneWidget);
    expect(find.text('هذا الفرع فقط'), findsOneWidget);
    expect(find.text('تأكيد السعر'), findsOneWidget);
  });

  testWidgets('renders per-product option price override scope', (
    tester,
  ) async {
    final cubit = AdminAssistantCubit(
      repository: _PreviewingRepository({
        'title': 'معاينة سعر خيار المنتج',
        'entity_label': 'المنتج',
        'product_name': 'آيس لاتيه',
        'confirm_label': 'تأكيد سعر الخيار',
        'expires_at': 'بعد خمس دقائق',
        'changes': [
          {'label': 'مجموعة الخيارات', 'before': '', 'after': 'الحجم'},
          {'label': 'الخيار', 'before': '', 'after': 'كبير'},
          {'label': 'فرق السعر', 'before': '4', 'after': '6'},
          {'label': 'نطاق التغيير', 'before': '', 'after': 'هذا المنتج فقط'},
          {
            'label': 'السعر الافتراضي للمجموعة',
            'before': '',
            'after': 'لن يتغير',
          },
        ],
      }),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 480,
              height: 700,
              child: BlocProvider.value(
                value: cubit,
                child: AdminAssistantPanel(onClose: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    await cubit.send('زود فرق سعر خيار الكبير في الآيس لاتيه إلى 6');
    await tester.pumpAndSettle();
    expect(find.text('معاينة سعر خيار المنتج'), findsOneWidget);
    expect(find.text('كبير'), findsOneWidget);
    expect(find.text('4 → 6'), findsOneWidget);
    expect(find.text('هذا المنتج فقط'), findsOneWidget);
    expect(find.text('لن يتغير'), findsOneWidget);
    expect(find.text('تأكيد سعر الخيار'), findsOneWidget);
  });

  test('uses an offline answer when the provider is unavailable', () async {
    final cubit = AdminAssistantCubit(repository: _OfflineRepository());
    addTearDown(cubit.close);

    await cubit.send('ما الفرق بين اللاتيه والكابتشينو؟');

    expect(cubit.state.hasError, isFalse);
    expect(
      cubit.state.messages.last.text,
      'إجابة محلية بدون الاتصال بالنموذج.',
    );
  });
}
