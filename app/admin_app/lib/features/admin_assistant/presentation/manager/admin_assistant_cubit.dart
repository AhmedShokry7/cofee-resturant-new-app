import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_catalog_action_router.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_repository.dart';

class AdminAssistantMessage {
  const AdminAssistantMessage({
    required this.role,
    required this.text,
    this.actionPreview,
    this.taskProgress,
    this.executionReceipt,
  });

  final String role;
  final String text;
  final Map<String, dynamic>? actionPreview;
  final AdminAssistantTaskProgress? taskProgress;
  final Map<String, dynamic>? executionReceipt;
  bool get isUser => role == 'user';

  Map<String, String> toPromptMessage() => {'role': role, 'content': text};
}

class AdminAssistantTaskStep {
  const AdminAssistantTaskStep({required this.tool, required this.succeeded});

  final String tool;
  final bool succeeded;
}

class AdminAssistantTaskProgress {
  const AdminAssistantTaskProgress({
    required this.state,
    required this.iterations,
    required this.executions,
    this.results = const [],
    this.taskId,
    this.planningSources = const [],
    this.retryAfterSeconds,
    this.recoveryReason,
  });

  final String state;
  final int iterations;
  final List<AdminAssistantTaskStep> executions;
  final List<AdminAssistantResultCard> results;

  /// Server ID for a client-reported conversation trace, not an execution receipt.
  final String? taskId;
  final List<String> planningSources;
  final int? retryAfterSeconds;
  final String? recoveryReason;

  factory AdminAssistantTaskProgress.fromJson(Map<String, dynamic> json) {
    final rows = json['executions'];
    final executions = rows is List
        ? rows
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .where((row) => row['tool'] is String && row['ok'] is bool)
              .map((row) {
                final tool = row['tool'] as String;
                return AdminAssistantTaskStep(
                  tool: tool.length <= 80 ? tool : tool.substring(0, 80),
                  succeeded: row['ok'] as bool,
                );
              })
              .take(8)
              .toList(growable: false)
        : const <AdminAssistantTaskStep>[];
    final state = json['state'];
    final rawCards = json['results'];
    final results = rawCards is List
        ? rawCards
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .where(
                (row) =>
                    row['tool'] is String &&
                    const {
                      'metrics',
                      'records',
                      'catalog',
                    }.contains(row['component']) &&
                    row['data'] is Map,
              )
              .take(6)
              .map(
                (row) => AdminAssistantResultCard(
                  tool: (row['tool'] as String).length <= 80
                      ? row['tool'] as String
                      : (row['tool'] as String).substring(0, 80),
                  component: row['component'] as String,
                  data: Map<String, dynamic>.from(row['data'] as Map),
                ),
              )
              .toList(growable: false)
        : const <AdminAssistantResultCard>[];
    return AdminAssistantTaskProgress(
      state: state is String ? state : 'completed',
      iterations: json['iterations'] is int
          ? (json['iterations'] as int).clamp(0, 3).toInt()
          : 0,
      executions: executions,
      results: results,
      taskId: json['task_id'] is String ? json['task_id'] as String : null,
      planningSources: json['planningSources'] is List
          ? (json['planningSources'] as List)
                .whereType<String>()
                .where(
                  (value) => const {
                    'native_tool_call',
                    'structured_model',
                    'deterministic_recovery',
                  }.contains(value),
                )
                .take(3)
                .toList(growable: false)
          : const [],
      retryAfterSeconds: json['retryAfterSeconds'] is int
          ? (json['retryAfterSeconds'] as int).clamp(1, 3600).toInt()
          : null,
      recoveryReason:
          const {
            'provider_rate_limited',
            'provider_timeout',
            'provider_network_error',
            'invalid_provider_response',
            'invalid_provider_tool_call',
            'invalid_structured_plan',
            'structured_plan_empty',
            'model_omitted_tool_call',
            'deterministic_recovery_unclassified',
          }.contains(json['recoveryReason'])
          ? json['recoveryReason'] as String
          : null,
    );
  }
}

class AdminAssistantResultCard {
  const AdminAssistantResultCard({
    required this.tool,
    required this.component,
    required this.data,
  });

  final String tool;
  final String component;
  final Map<String, dynamic> data;
}

class AdminAssistantConversation {
  const AdminAssistantConversation({
    required this.id,
    required this.title,
    required this.messages,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final List<AdminAssistantMessage> messages;
  final DateTime updatedAt;
}

class AdminAssistantState {
  const AdminAssistantState({
    this.messages = const [],
    this.conversations = const [],
    this.activeConversationId = 'conversation-1',
    this.isSending = false,
    this.isRestoringHistory = false,
    this.hasPendingConfirmation = false,
    this.historyUnavailable = false,
    this.executionReceipts = const [],
    this.authoritativeExecutionTasks = const [],
    this.authoritativeAgentTaskRuns = const [],
    this.failure = AdminAssistantFailure.none,
  });

  final List<AdminAssistantMessage> messages;
  final List<AdminAssistantConversation> conversations;
  final String activeConversationId;
  final bool isSending;
  final bool isRestoringHistory;
  final bool hasPendingConfirmation;
  final bool historyUnavailable;
  final List<Map<String, dynamic>> executionReceipts;
  final List<Map<String, dynamic>> authoritativeExecutionTasks;
  final List<Map<String, dynamic>> authoritativeAgentTaskRuns;
  final AdminAssistantFailure failure;
  bool get hasError => failure != AdminAssistantFailure.none;

  AdminAssistantState copyWith({
    List<AdminAssistantMessage>? messages,
    List<AdminAssistantConversation>? conversations,
    String? activeConversationId,
    bool? isSending,
    bool? isRestoringHistory,
    bool? hasPendingConfirmation,
    bool? historyUnavailable,
    List<Map<String, dynamic>>? executionReceipts,
    List<Map<String, dynamic>>? authoritativeExecutionTasks,
    List<Map<String, dynamic>>? authoritativeAgentTaskRuns,
    AdminAssistantFailure? failure,
  }) => AdminAssistantState(
    messages: messages ?? this.messages,
    conversations: conversations ?? this.conversations,
    activeConversationId: activeConversationId ?? this.activeConversationId,
    isSending: isSending ?? this.isSending,
    isRestoringHistory: isRestoringHistory ?? this.isRestoringHistory,
    hasPendingConfirmation:
        hasPendingConfirmation ?? this.hasPendingConfirmation,
    historyUnavailable: historyUnavailable ?? this.historyUnavailable,
    executionReceipts: executionReceipts ?? this.executionReceipts,
    authoritativeExecutionTasks:
        authoritativeExecutionTasks ?? this.authoritativeExecutionTasks,
    authoritativeAgentTaskRuns:
        authoritativeAgentTaskRuns ?? this.authoritativeAgentTaskRuns,
    failure: failure ?? this.failure,
  );
}

enum AdminAssistantFailure { none, provider, session, network }

const _automaticAgentReadRecoveryDelay = Duration(seconds: 120);

class AdminAssistantCubit extends Cubit<AdminAssistantState> {
  AdminAssistantCubit({
    AdminAssistantRepository? repository,
    AdminSession? session,
  }) : _repository = repository ?? AdminAssistantRepository(session: session),
       super(const AdminAssistantState()) {
    _restoreConversations();
  }

  final AdminAssistantRepository _repository;
  int _conversationSequence = 1;
  Future<void> _persistenceQueue = Future<void>.value();
  bool _isRestoringHistory = false;
  bool _isDeletingConversation = false;
  bool _isCapturingReceipt = false;
  bool _isCancellingExecutionTask = false;
  bool _isAutomaticallyResumingAgentTask = false;
  Timer? _agentTaskRefreshTimer;
  String? _agentTaskRefreshConversationId;
  int _agentTaskRefreshAttempts = 0;
  final Set<String> _attemptedTaskRecoveryIds = {};
  final Set<String> _attemptedAgentReadRecoveryIds = {};
  String? _pageContext;
  Map<String, dynamic> _agentContext = const {};
  final Map<String, Map<String, dynamic>> _conversationAgentContexts = {};

  void setPageContext(String pageId, {String? selectedRecord}) {
    if (!RegExp(r'^[a-z][a-z0-9_-]{0,63}$').hasMatch(pageId)) return;
    final safeRecord = selectedRecord
        ?.replaceAll(RegExp(r'[\u0000-\u001f\u007f]'), ' ')
        .trim();
    final recordReference = safeRecord == null || safeRecord.length <= 80
        ? safeRecord
        : safeRecord.substring(0, 80);
    _pageContext = safeRecord == null || safeRecord.isEmpty
        ? 'page=$pageId'
        : 'page=$pageId; selected record reference=$recordReference';
  }

  Future<void> _restoreConversations() async {
    if (_isRestoringHistory || isClosed) return;
    _isRestoringHistory = true;
    emit(state.copyWith(isRestoringHistory: true));
    try {
      final rows = await _repository.loadConversations();
      if (!isClosed && state.historyUnavailable) {
        emit(state.copyWith(historyUnavailable: false));
      }
      if (isClosed || rows.isEmpty) return;
      final restored = <AdminAssistantConversation>[];
      for (final row in rows.take(30)) {
        final id = row['id'];
        final rawMessages = row['messages'];
        if (id is! String || rawMessages is! List) continue;
        final messages = rawMessages
            .whereType<Map>()
            .map((raw) {
              final message = Map<String, dynamic>.from(raw);
              return AdminAssistantMessage(
                role: message['role'] is String
                    ? message['role'] as String
                    : 'assistant',
                text: message['text'] is String
                    ? message['text'] as String
                    : '',
                taskProgress: message['task'] is Map
                    ? AdminAssistantTaskProgress.fromJson(
                        Map<String, dynamic>.from(message['task'] as Map),
                      )
                    : null,
              );
            })
            .where(
              (message) =>
                  const {'user', 'assistant'}.contains(message.role) &&
                  message.text.isNotEmpty,
            )
            .take(100)
            .toList(growable: false);
        final updated =
            DateTime.tryParse('${row['updated_at'] ?? ''}') ?? DateTime.now();
        restored.add(
          AdminAssistantConversation(
            id: id,
            title: row['title'] is String
                ? row['title'] as String
                : 'New conversation',
            messages: List.unmodifiable(messages),
            updatedAt: updated,
          ),
        );
      }
      if (restored.isEmpty || isClosed) return;
      final existing = state.messages.isEmpty
          ? state.conversations
          : _upsertConversation(
              state.conversations,
              state.activeConversationId,
              state.messages,
            );
      final seenIds = existing.map((item) => item.id).toSet();
      final merged = [
        ...existing,
        ...restored.where((item) => !seenIds.contains(item.id)),
      ].take(30).toList(growable: false);
      final preserveActive =
          state.messages.isNotEmpty ||
          state.activeConversationId != 'conversation-1';
      final numericIds = merged.map(
        (conversation) =>
            int.tryParse(
              conversation.id.startsWith('conversation-')
                  ? conversation.id.substring('conversation-'.length)
                  : '',
            ) ??
            1,
      );
      _conversationSequence = numericIds.fold<int>(
        1,
        (maxId, id) => id > maxId ? id : maxId,
      );
      emit(
        state.copyWith(
          conversations: merged,
          messages: preserveActive ? state.messages : merged.first.messages,
          activeConversationId: preserveActive
              ? state.activeConversationId
              : merged.first.id,
        ),
      );
      await _loadExecutionReceipts(state.activeConversationId);
      await _loadAuthoritativeExecutionTasks(state.activeConversationId);
      await _loadAuthoritativeAgentTaskRuns(state.activeConversationId);
      await _loadConversationTasks(state.activeConversationId);
    } on AdminAssistantHistoryUnavailableException {
      if (!isClosed) emit(state.copyWith(historyUnavailable: true));
    } catch (_) {
      if (!isClosed) emit(state.copyWith(historyUnavailable: true));
    } finally {
      _isRestoringHistory = false;
      if (!isClosed) emit(state.copyWith(isRestoringHistory: false));
    }
  }

  Future<void> retryConversationRestore() => _restoreConversations();

  Future<void> _loadExecutionReceipts(String conversationId) async {
    final rows = await _repository.loadExecutionReceipts(conversationId);
    if (isClosed || state.activeConversationId != conversationId) return;
    emit(
      state.copyWith(executionReceipts: rows.take(30).toList(growable: false)),
    );
  }

  Future<void> _loadAuthoritativeExecutionTasks(String conversationId) async {
    var rows = await _repository.loadAuthoritativeExecutionTasks(
      conversationId,
    );
    final recoverable = rows
        .where(
          (task) =>
              task['state'] == 'pending_confirmation' &&
              (task['source_consumed'] == true ||
                  task['source_expired'] == true) &&
              task['task_id'] is String &&
              !_attemptedTaskRecoveryIds.contains(task['task_id']),
        )
        .take(5)
        .toList(growable: false);
    for (final task in recoverable) {
      final taskId = task['task_id'] as String;
      _attemptedTaskRecoveryIds.add(taskId);
      await _repository.recoverAuthoritativeExecutionTask(taskId);
    }
    if (recoverable.isNotEmpty) {
      rows = await _repository.loadAuthoritativeExecutionTasks(conversationId);
    }
    if (isClosed || state.activeConversationId != conversationId) return;
    emit(
      state.copyWith(
        authoritativeExecutionTasks: rows.take(50).toList(growable: false),
      ),
    );
  }

  Future<void> _loadAuthoritativeAgentTaskRuns(String conversationId) async {
    final rows = await _repository.loadAuthoritativeAgentTaskRuns(
      conversationId,
    );
    if (isClosed || state.activeConversationId != conversationId) return;
    if (rows.isEmpty &&
        state.authoritativeAgentTaskRuns.any(
          (task) => task['state'] == 'running',
        )) {
      // The repository uses an empty list for a temporary read failure too.
      // Keep the last owner-scoped running task and retry the bounded refresh.
      _scheduleAgentTaskRefresh(conversationId);
      return;
    }
    emit(
      state.copyWith(
        authoritativeAgentTaskRuns: rows.take(50).toList(growable: false),
      ),
    );
    if (rows.any((task) => task['state'] == 'running')) {
      _scheduleAgentTaskRefresh(conversationId);
    } else {
      _agentTaskRefreshTimer?.cancel();
      _agentTaskRefreshTimer = null;
      _agentTaskRefreshConversationId = null;
      _agentTaskRefreshAttempts = 0;
    }
    if (_isAutomaticallyResumingAgentTask ||
        state.isSending ||
        state.hasPendingConfirmation ||
        _isCancellingExecutionTask) {
      return;
    }
    final candidate = rows.cast<Map<String, dynamic>?>().firstWhere(
      (task) =>
          task != null &&
          !_attemptedAgentReadRecoveryIds.contains(task['task_id']) &&
          canAutomaticallyResumeReadOnlyAgentTask(task),
      orElse: () => null,
    );
    if (candidate == null || candidate['task_id'] is! String) return;
    final taskId = candidate['task_id'] as String;
    _attemptedAgentReadRecoveryIds.add(taskId);
    _isAutomaticallyResumingAgentTask = true;
    unawaited(_automaticallyResumeReadOnlyAgentTask(conversationId, candidate));
  }

  void _scheduleAgentTaskRefresh(String conversationId) {
    if (_agentTaskRefreshConversationId != conversationId) {
      _agentTaskRefreshTimer?.cancel();
      _agentTaskRefreshTimer = null;
      _agentTaskRefreshConversationId = conversationId;
      _agentTaskRefreshAttempts = 0;
    }
    if (_agentTaskRefreshTimer != null || _agentTaskRefreshAttempts >= 18) {
      return;
    }
    _agentTaskRefreshTimer = Timer(const Duration(seconds: 5), () {
      _agentTaskRefreshTimer = null;
      if (isClosed || state.activeConversationId != conversationId) return;
      _agentTaskRefreshAttempts++;
      unawaited(_loadAuthoritativeAgentTaskRuns(conversationId));
    });
  }

  @override
  Future<void> close() {
    _agentTaskRefreshTimer?.cancel();
    return super.close();
  }

  /// Client state only selects an old read-only run for a resume request. The
  /// server's fenced lease, saved-turn hash, owner, current permissions, and
  /// persisted plan remain authoritative and can reject the recovery.
  static bool canAutomaticallyResumeReadOnlyAgentTask(
    Map<String, dynamic> task, {
    DateTime? now,
  }) {
    if (!const {
      'running',
      'partially_completed',
      'blocked',
    }.contains(task['state'])) {
      return false;
    }
    if (task['task_id'] is! String ||
        task['request_message_ordinal'] is! int ||
        (task['request_message_ordinal'] as int) < 1) {
      return false;
    }
    final updatedAt = DateTime.tryParse('${task['updated_at'] ?? ''}');
    final lastUpdate = updatedAt?.toUtc();
    if (lastUpdate == null ||
        (now ?? DateTime.now().toUtc()).toUtc().difference(lastUpdate) <
            _automaticAgentReadRecoveryDelay) {
      return false;
    }
    final rawSteps = task['steps'];
    if (rawSteps is! List || rawSteps.isEmpty) return false;
    var hasIncompleteRead = false;
    for (final rawStep in rawSteps) {
      if (rawStep is! Map) return false;
      final step = Map<String, dynamic>.from(rawStep);
      if (step['risk'] != 'read_only') return false;
      if (const {
        'planned',
        'running',
        'failed',
        'blocked',
      }.contains(step['state'])) {
        hasIncompleteRead = true;
      }
    }
    return hasIncompleteRead;
  }

  Future<void> _automaticallyResumeReadOnlyAgentTask(
    String conversationId,
    Map<String, dynamic> task,
  ) async {
    try {
      if (isClosed || state.activeConversationId != conversationId) return;
      await resumeAuthoritativeAgentTaskRun(task);
    } finally {
      _isAutomaticallyResumingAgentTask = false;
    }
  }

  Future<bool> cancelAuthoritativeExecutionTask(String taskId) async {
    if (isClosed || _isCancellingExecutionTask || state.isSending) return false;
    final conversationId = state.activeConversationId;
    _isCancellingExecutionTask = true;
    try {
      final cancelled = await _repository.cancelAuthoritativeExecutionTask(
        taskId,
      );
      if (cancelled == null ||
          isClosed ||
          state.activeConversationId != conversationId) {
        return false;
      }
      await _loadAuthoritativeExecutionTasks(conversationId);
      await _loadAuthoritativeAgentTaskRuns(conversationId);
      return true;
    } finally {
      _isCancellingExecutionTask = false;
    }
  }

  Future<bool> cancelAuthoritativeAgentTaskRun(String taskId) async {
    if (isClosed || _isCancellingExecutionTask || state.isSending) return false;
    final conversationId = state.activeConversationId;
    _isCancellingExecutionTask = true;
    try {
      final result = await _repository.cancelAuthoritativeAgentTaskRun(taskId);
      if (result == null ||
          isClosed ||
          state.activeConversationId != conversationId) {
        return false;
      }
      final stateValue = result['state'];
      final cancelled =
          result['cancelled'] == true || stateValue == 'partially_completed';
      await _loadAuthoritativeExecutionTasks(conversationId);
      await _loadAuthoritativeAgentTaskRuns(conversationId);
      return cancelled;
    } finally {
      _isCancellingExecutionTask = false;
    }
  }

  Future<bool> resumeAuthoritativeAgentTaskRun(
    Map<String, dynamic> task,
  ) async {
    if (isClosed || _isCancellingExecutionTask || state.isSending) return false;
    final taskId = task['task_id'];
    final ordinal = task['request_message_ordinal'];
    if (taskId is! String || ordinal is! int || ordinal < 1) return false;
    final messageIndex = ordinal - 1;
    if (messageIndex >= state.messages.length ||
        state.messages[messageIndex].role != 'user') {
      return false;
    }
    final originalQuery = state.messages[messageIndex].text;
    final history = state.messages
        .take(messageIndex)
        .map((message) => message.toPromptMessage())
        .toList(growable: false);
    final conversationId = state.activeConversationId;
    _isCancellingExecutionTask = true;
    emit(state.copyWith(isSending: true, failure: AdminAssistantFailure.none));
    try {
      await _persistenceQueue;
      if (isClosed || state.activeConversationId != conversationId) {
        return false;
      }
      final answer = await _repository.resumeAuthoritativeAgentTaskRun(
        history: history,
        query: originalQuery,
        conversationId: conversationId,
        taskId: taskId,
      );
      if (isClosed || state.activeConversationId != conversationId) {
        return false;
      }
      final continuation = _repository.takeAgentContext();
      if (continuation != null) {
        _agentContext = continuation;
        _conversationAgentContexts[conversationId] = continuation;
      }
      _appendReply(state.messages, answer, taskProgress: _takeTaskProgress());
      unawaited(_loadAuthoritativeAgentTaskRuns(conversationId));
      return true;
    } on AdminAssistantSessionException {
      if (!isClosed) {
        emit(
          state.copyWith(
            isSending: false,
            failure: AdminAssistantFailure.session,
          ),
        );
      }
      return false;
    } on AdminAssistantProviderException {
      if (!isClosed) {
        emit(
          state.copyWith(
            isSending: false,
            failure: AdminAssistantFailure.provider,
          ),
        );
      }
      return false;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isSending: false,
            failure: AdminAssistantFailure.network,
          ),
        );
      }
      return false;
    } finally {
      _isCancellingExecutionTask = false;
    }
  }

  Future<bool> retryAuthoritativeTaskRecovery(String taskId) async {
    if (isClosed || _isCancellingExecutionTask || state.isSending) return false;
    final conversationId = state.activeConversationId;
    _isCancellingExecutionTask = true;
    try {
      _attemptedTaskRecoveryIds.remove(taskId);
      final recovered = await _repository.recoverAuthoritativeExecutionTask(
        taskId,
      );
      _attemptedTaskRecoveryIds.add(taskId);
      if (recovered == null ||
          isClosed ||
          state.activeConversationId != conversationId) {
        return false;
      }
      await _loadAuthoritativeExecutionTasks(conversationId);
      await _loadAuthoritativeAgentTaskRuns(conversationId);
      return true;
    } finally {
      _isCancellingExecutionTask = false;
    }
  }

  Future<void> _loadConversationTasks(String conversationId) async {
    final rows = await _repository.loadConversationTasks(conversationId);
    if (isClosed ||
        state.activeConversationId != conversationId ||
        rows.isEmpty) {
      return;
    }
    final ids = <int, String>{};
    for (final row in rows) {
      if (row['message_ordinal'] is int &&
          row['id'] is String &&
          row['provenance'] == 'client_conversation_trace') {
        ids[row['message_ordinal'] as int] = row['id'] as String;
      }
    }
    final updated = [...state.messages];
    var changed = false;
    for (var index = 0; index < updated.length; index++) {
      final progress = updated[index].taskProgress;
      final taskId = ids[index + 1];
      if (progress == null || taskId == null || progress.taskId == taskId) {
        continue;
      }
      final message = updated[index];
      updated[index] = AdminAssistantMessage(
        role: message.role,
        text: message.text,
        actionPreview: message.actionPreview,
        executionReceipt: message.executionReceipt,
        taskProgress: AdminAssistantTaskProgress(
          state: progress.state,
          iterations: progress.iterations,
          executions: progress.executions,
          results: progress.results,
          taskId: taskId,
          planningSources: progress.planningSources,
          retryAfterSeconds: progress.retryAfterSeconds,
          recoveryReason: progress.recoveryReason,
        ),
      );
      changed = true;
    }
    if (changed) {
      emit(
        state.copyWith(
          messages: updated,
          conversations: _upsertConversation(
            state.conversations,
            conversationId,
            updated,
          ),
        ),
      );
    }
  }

  /// Retries only receipt capture. The confirmed business action is never run
  /// again; the server rechecks its consumed preview and returns the same ID.
  Future<bool> retryExecutionReceipt(Map<String, dynamic> receipt) async {
    if (isClosed ||
        _isCapturingReceipt ||
        state.isSending ||
        receipt['id'] is String ||
        (receipt['source_preview_id'] is! String &&
            receipt['source_approval_token'] is! String)) {
      return false;
    }
    final conversationId = state.activeConversationId;
    final index = state.messages.indexWhere(
      (message) => identical(message.executionReceipt, receipt),
    );
    if (index < 0) return false;
    _isCapturingReceipt = true;
    try {
      _persistConversation(conversationId, state.messages);
      await _persistenceQueue;
      final saved = await _repository.captureExecutionReceipt(
        conversationId: conversationId,
        receipt: receipt,
      );
      if (saved == null ||
          isClosed ||
          state.activeConversationId != conversationId) {
        return false;
      }
      final messages = [...state.messages];
      final old = messages[index];
      if (!identical(old.executionReceipt, receipt)) return false;
      messages[index] = AdminAssistantMessage(
        role: old.role,
        text: old.text,
        actionPreview: old.actionPreview,
        taskProgress: old.taskProgress,
        executionReceipt: saved,
      );
      emit(
        state.copyWith(
          messages: messages,
          conversations: _upsertConversation(
            state.conversations,
            conversationId,
            messages,
          ),
        ),
      );
      unawaited(_loadExecutionReceipts(conversationId));
      unawaited(_loadAuthoritativeExecutionTasks(conversationId));
      unawaited(_loadAuthoritativeAgentTaskRuns(conversationId));
      return true;
    } catch (_) {
      return false;
    } finally {
      _isCapturingReceipt = false;
    }
  }

  void _persistConversation(String id, List<AdminAssistantMessage> messages) {
    if (messages.isEmpty) return;
    final title =
        messages.where((message) => message.isUser).firstOrNull?.text ??
        'New conversation';
    final snapshot = messages
        .map(
          (message) => <String, dynamic>{
            'role': message.role,
            'text': message.text,
            if (message.taskProgress case final progress?)
              'task': {
                'state': progress.state,
                'iterations': progress.iterations,
                'executions': [
                  for (final step in progress.executions)
                    {'tool': step.tool, 'ok': step.succeeded},
                ],
                'planningSources': progress.planningSources,
                if (progress.retryAfterSeconds != null)
                  'retryAfterSeconds': progress.retryAfterSeconds,
                if (progress.recoveryReason != null)
                  'recoveryReason': progress.recoveryReason,
              },
          },
        )
        .toList(growable: false);
    final lastMessage = messages.last;
    _persistenceQueue = _persistenceQueue.then((_) async {
      final saved = await _repository.saveConversation(
        id: id,
        title: title.length > 48 ? '${title.substring(0, 48)}…' : title,
        messages: snapshot,
      );
      if (!saved || lastMessage.taskProgress == null) return;
      final taskId = await _repository.captureConversationTask(
        conversationId: id,
        messageOrdinal: messages.length,
      );
      if (taskId == null || isClosed || state.activeConversationId != id) {
        return;
      }
      final index = state.messages.indexWhere(
        (message) => identical(message, lastMessage),
      );
      if (index < 0) return;
      final current = state.messages[index];
      final progress = current.taskProgress;
      if (progress == null || progress.taskId == taskId) return;
      final updated = [...state.messages];
      updated[index] = AdminAssistantMessage(
        role: current.role,
        text: current.text,
        actionPreview: current.actionPreview,
        executionReceipt: current.executionReceipt,
        taskProgress: AdminAssistantTaskProgress(
          state: progress.state,
          iterations: progress.iterations,
          executions: progress.executions,
          results: progress.results,
          planningSources: progress.planningSources,
          retryAfterSeconds: progress.retryAfterSeconds,
          recoveryReason: progress.recoveryReason,
          taskId: taskId,
        ),
      );
      emit(
        state.copyWith(
          messages: updated,
          conversations: _upsertConversation(state.conversations, id, updated),
        ),
      );
    });
  }

  bool newConversation() {
    if (_isDeletingConversation ||
        _isCapturingReceipt ||
        state.isSending ||
        state.hasPendingConfirmation) {
      return false;
    }
    final conversations = _upsertConversation(
      state.conversations,
      state.activeConversationId,
      state.messages,
    );
    final previousConversationId = state.activeConversationId;
    final previousMessages = state.messages;
    _conversationAgentContexts[previousConversationId] = _agentContext;
    _agentContext = const {};
    _conversationSequence++;
    final id = 'conversation-$_conversationSequence';
    emit(
      state.copyWith(
        messages: const [],
        conversations: conversations,
        activeConversationId: id,
        executionReceipts: const [],
        authoritativeExecutionTasks: const [],
        authoritativeAgentTaskRuns: const [],
        failure: AdminAssistantFailure.none,
      ),
    );
    _persistConversation(previousConversationId, previousMessages);
    return true;
  }

  bool selectConversation(String id) {
    if (_isDeletingConversation ||
        _isCapturingReceipt ||
        state.isSending ||
        state.hasPendingConfirmation ||
        id == state.activeConversationId) {
      return false;
    }
    final conversations = _upsertConversation(
      state.conversations,
      state.activeConversationId,
      state.messages,
    );
    final previousConversationId = state.activeConversationId;
    final previousMessages = state.messages;
    _conversationAgentContexts[previousConversationId] = _agentContext;
    final selected = conversations.where((item) => item.id == id).firstOrNull;
    if (selected == null) {
      return false;
    }
    _agentContext = _conversationAgentContexts[id] ?? const {};
    emit(
      state.copyWith(
        messages: selected.messages,
        conversations: conversations,
        activeConversationId: id,
        executionReceipts: const [],
        authoritativeExecutionTasks: const [],
        authoritativeAgentTaskRuns: const [],
        failure: AdminAssistantFailure.none,
      ),
    );
    _persistConversation(previousConversationId, previousMessages);
    unawaited(_loadExecutionReceipts(id));
    unawaited(_loadAuthoritativeExecutionTasks(id));
    unawaited(_loadAuthoritativeAgentTaskRuns(id));
    unawaited(_loadConversationTasks(id));
    return true;
  }

  Future<bool> deleteConversation(String id) async {
    if (_isDeletingConversation ||
        _isCapturingReceipt ||
        state.isSending ||
        state.hasPendingConfirmation) {
      return false;
    }
    if (!state.conversations.any((item) => item.id == id)) return false;
    _isDeletingConversation = true;
    try {
      await _persistenceQueue;
      if (!await _repository.deleteConversation(id) || isClosed) return false;
      final remaining = state.conversations
          .where((item) => item.id != id)
          .toList(growable: false);
      _conversationAgentContexts.remove(id);
      if (id == state.activeConversationId) {
        _conversationSequence++;
        _agentContext = const {};
        emit(
          state.copyWith(
            messages: const [],
            conversations: remaining,
            activeConversationId: 'conversation-$_conversationSequence',
            executionReceipts: const [],
            authoritativeExecutionTasks: const [],
            authoritativeAgentTaskRuns: const [],
            failure: AdminAssistantFailure.none,
          ),
        );
      } else {
        emit(state.copyWith(conversations: remaining));
      }
      return true;
    } finally {
      _isDeletingConversation = false;
    }
  }

  Future<void> send(String raw) async {
    final query = raw.trim();
    if (query.isEmpty ||
        _isDeletingConversation ||
        _isCapturingReceipt ||
        state.isSending ||
        query.length > 4000) {
      return;
    }

    final normalized = AdminAssistantCatalogActionParser.normalize(query);
    if (state.messages.any(
          (message) =>
              message.taskProgress?.state == 'pending_confirmation' &&
              message.actionPreview == null,
        ) &&
        !_repository.hasPendingAction &&
        (AdminAssistantCatalogActionParser.isConfirm(normalized) ||
            AdminAssistantCatalogActionParser.isCancel(normalized))) {
      final pendingMessages = [
        ...state.messages,
        AdminAssistantMessage(role: 'user', text: query),
      ];
      final boundedMessages = pendingMessages.length <= 100
          ? pendingMessages
          : pendingMessages.sublist(pendingMessages.length - 100);
      _appendReply(
        boundedMessages,
        AppLocale.instance.isArabic
            ? 'المعاينة السابقة غير متاحة للتأكيد بعد استعادة المحادثة. اطلب معاينة جديدة ثم راجعها قبل الموافقة.'
            : 'The earlier preview cannot be confirmed after restoring this conversation. Request and review a fresh preview before approving.',
        taskProgress: const AdminAssistantTaskProgress(
          state: 'blocked',
          iterations: 0,
          executions: [],
        ),
      );
      return;
    }

    final priorMessages = state.messages;
    final userMessage = AdminAssistantMessage(role: 'user', text: query);
    final appendedMessages = [...priorMessages, userMessage];
    final pendingMessages = appendedMessages.length <= 100
        ? appendedMessages
        : appendedMessages.sublist(appendedMessages.length - 100);
    // The repository creates a bounded prompt window and an extractive
    // summary from older saved turns. Keeping the complete local history here
    // lets restored conversations retain references without treating prior
    // task traces as current server execution state.
    final contextMessages = priorMessages;
    emit(
      state.copyWith(
        messages: pendingMessages,
        conversations: _upsertConversation(
          state.conversations,
          state.activeConversationId,
          pendingMessages,
        ),
        isSending: true,
        failure: AdminAssistantFailure.none,
      ),
    );
    _persistConversation(state.activeConversationId, pendingMessages);

    try {
      // A confirmation-gated server task is bound to an owned conversation.
      // Wait until the latest user turn is saved before asking the Edge
      // Function to create that authoritative pending task.
      await _persistenceQueue;
      if (isClosed) return;
      final answer = await _repository.reply(
        history: contextMessages
            .map((message) => message.toPromptMessage())
            .toList(growable: false),
        query: query,
        conversationId: state.activeConversationId,
        pageContext: _pageContext,
        agentContext: _agentContext,
      );
      if (isClosed) return;
      final continuation = _repository.takeAgentContext();
      if (continuation != null) {
        _agentContext = continuation;
        _conversationAgentContexts[state.activeConversationId] = continuation;
      }
      final receipt = _repository.takeExecutionReceipt();
      Map<String, dynamic>? serverReceipt;
      if (receipt != null &&
          (receipt['source_preview_id'] is String ||
              receipt['source_approval_token'] is String)) {
        await _persistenceQueue;
        serverReceipt = await _repository.captureExecutionReceipt(
          conversationId: state.activeConversationId,
          receipt: receipt,
        );
        if (isClosed) return;
      }
      _appendReply(
        pendingMessages,
        _repository.usedCloudFallback
            ? (AppLocale.instance.isArabic
                      ? 'تعذّر التشغيل المحلي. استُخدم المسار السحابي.\n'
                      : 'Local inference unavailable. Used cloud routing.\n') +
                  answer
            : answer,
        actionPreview: _repository.takeActionPreview(),
        taskProgress: _takeTaskProgress(),
        executionReceipt: serverReceipt ?? receipt,
      );
      unawaited(_loadAuthoritativeExecutionTasks(state.activeConversationId));
      unawaited(_loadAuthoritativeAgentTaskRuns(state.activeConversationId));
      if (serverReceipt != null) {
        unawaited(_loadExecutionReceipts(state.activeConversationId));
      }
    } on AdminAssistantSessionException {
      if (isClosed) return;
      emit(
        state.copyWith(
          isSending: false,
          conversations: _upsertConversation(
            state.conversations,
            state.activeConversationId,
            state.messages,
          ),
          failure: AdminAssistantFailure.session,
        ),
      );
    } on AdminAssistantProviderException {
      if (isClosed) return;
      await _sendOfflineReply(pendingMessages, contextMessages, query);
    } catch (_) {
      if (isClosed) return;
      await _sendOfflineReply(pendingMessages, contextMessages, query);
    }
  }

  Future<void> _sendOfflineReply(
    List<AdminAssistantMessage> pendingMessages,
    List<AdminAssistantMessage> priorMessages,
    String query,
  ) async {
    try {
      final answer = await _repository.offlineReply(
        query,
        history: priorMessages
            .take(12)
            .map((message) => message.toPromptMessage())
            .toList(growable: false),
      );
      if (isClosed) return;
      _appendReply(pendingMessages, answer);
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isSending: false,
          conversations: _upsertConversation(
            state.conversations,
            state.activeConversationId,
            state.messages,
          ),
          failure: AdminAssistantFailure.network,
        ),
      );
    }
  }

  void _appendReply(
    List<AdminAssistantMessage> pendingMessages,
    String answer, {
    Map<String, dynamic>? actionPreview,
    AdminAssistantTaskProgress? taskProgress,
    Map<String, dynamic>? executionReceipt,
  }) {
    final messages = [
      ...pendingMessages,
      AdminAssistantMessage(
        role: 'assistant',
        text: answer,
        actionPreview: actionPreview,
        taskProgress: taskProgress,
        executionReceipt: executionReceipt,
      ),
    ];
    emit(
      state.copyWith(
        messages: messages,
        conversations: _upsertConversation(
          state.conversations,
          state.activeConversationId,
          messages,
        ),
        isSending: false,
        hasPendingConfirmation:
            _repository.hasPendingAction || actionPreview != null,
        failure: AdminAssistantFailure.none,
      ),
    );
    _persistConversation(state.activeConversationId, messages);
  }

  AdminAssistantTaskProgress? _takeTaskProgress() {
    final value = _repository.takeTaskProgress();
    return value == null ? null : AdminAssistantTaskProgress.fromJson(value);
  }

  List<AdminAssistantConversation> _upsertConversation(
    List<AdminAssistantConversation> current,
    String id,
    List<AdminAssistantMessage> messages,
  ) {
    if (messages.isEmpty) {
      return current.where((item) => item.id != id).toList(growable: false);
    }
    final firstUserMessage = messages.where((item) => item.isUser).firstOrNull;
    final title = firstUserMessage == null
        ? 'New conversation'
        : (firstUserMessage.text.length > 48
              ? '${firstUserMessage.text.substring(0, 48)}…'
              : firstUserMessage.text);
    final retainedMessages = messages.length <= 100
        ? messages
        : messages.sublist(messages.length - 100);
    final entry = AdminAssistantConversation(
      id: id,
      title: title,
      messages: List.unmodifiable(retainedMessages),
      updatedAt: DateTime.now(),
    );
    return [entry, ...current.where((item) => item.id != id).take(29)];
  }
}
