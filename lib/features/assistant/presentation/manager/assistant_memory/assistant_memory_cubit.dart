import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/assistant/data/assistant_server_memory.dart';

/// The screen where a customer reads, and takes back, what the assistant knows
/// about them.
///
/// It is separate from [AssistantCubit] on purpose: the chat cubit owns a
/// conversation, this one owns a legal relationship with the database. A
/// customer should be able to open their memory without starting a chat, and
/// the review must not disappear because they closed the sheet.
class AssistantMemoryViewState {
  const AssistantMemoryViewState({
    this.loading = true,
    this.signedIn = true,
    this.consent = const AssistantMemoryConsent(),
    this.memories = const [],
    this.erased = false,
    this.errorMessage,
    this.loadFailed = false,
  });

  final bool loading;

  /// False when there is no account to hold a memory, so the screen can say so
  /// instead of showing an empty list that will never fill.
  final bool signedIn;
  final AssistantMemoryConsent consent;
  final List<AssistantMemoryItem> memories;

  /// Set once after a delete-everything, so the list can say what happened
  /// rather than look broken.
  final bool erased;
  final String? errorMessage;
  final bool loadFailed;

  AssistantMemoryViewState copyWith({
    bool? loading,
    bool? signedIn,
    AssistantMemoryConsent? consent,
    List<AssistantMemoryItem>? memories,
    bool? erased,
    String? errorMessage,
    bool clearError = false,
    bool? loadFailed,
  }) {
    return AssistantMemoryViewState(
      loading: loading ?? this.loading,
      signedIn: signedIn ?? this.signedIn,
      consent: consent ?? this.consent,
      memories: memories ?? this.memories,
      erased: erased ?? this.erased,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      loadFailed: loadFailed ?? this.loadFailed,
    );
  }
}

class AssistantMemoryCubit extends Cubit<AssistantMemoryViewState> {
  AssistantMemoryCubit({
    required this._store,
    bool signedIn = true,
    this.currentUserId,
    this.userIdChanges,
  }) : super(
         AssistantMemoryViewState(
           signedIn: signedIn,
           // An account with no consent row has no version string; showing the
           // switch off is the same truth in both cases.
           consent: const AssistantMemoryConsent(),
         ),
       );

  final AssistantMemoryStore _store;
  final String? Function()? currentUserId;
  final Stream<String?>? userIdChanges;
  Future<void> _pendingMutation = Future<void>.value();
  int _loadGeneration = 0;
  int _scopeRevision = 0;
  String? _activeUserId;
  StreamSubscription<String?>? _userIdSubscription;

  void start() {
    _activeUserId = currentUserId?.call();
    final changes = userIdChanges;
    if (changes != null) {
      _userIdSubscription = changes.listen(_changeUser);
    }
    unawaited(load());
  }

  void _changeUser(String? userId) {
    final normalized = userId?.trim();
    final nextUserId = normalized == null || normalized.isEmpty
        ? null
        : normalized;
    if (nextUserId == _activeUserId) return;
    _activeUserId = nextUserId;
    ++_scopeRevision;
    ++_loadGeneration;
    final signedIn = nextUserId != null;
    emit(
      AssistantMemoryViewState(
        loading: signedIn,
        signedIn: signedIn,
        consent: const AssistantMemoryConsent(),
        memories: const [],
      ),
    );
    if (signedIn) unawaited(load());
  }

  bool _isCurrentScope(int revision) {
    if (isClosed || revision != _scopeRevision) return false;
    final readUserId = currentUserId;
    if (readUserId == null) return true;
    try {
      final live = readUserId()?.trim();
      final liveUserId = live == null || live.isEmpty ? null : live;
      return liveUserId == _activeUserId;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> close() async {
    ++_scopeRevision;
    ++_loadGeneration;
    await _userIdSubscription?.cancel();
    return super.close();
  }

  Future<void> load() async {
    if (isClosed) return;
    final generation = ++_loadGeneration;
    final scopeRevision = _scopeRevision;
    if (!_isCurrentScope(scopeRevision)) return;
    emit(state.copyWith(loading: true, loadFailed: false, clearError: true));
    if (!state.signedIn) {
      emit(state.copyWith(loading: false));
      return;
    }
    try {
      final consent = await _store.consent();
      if (!_isCurrentScope(scopeRevision) || generation != _loadGeneration) {
        return;
      }
      final memories = consent.memoryEnabled
          ? await _store.recall(limit: 40)
          : const <AssistantMemoryItem>[];
      if (!_isCurrentScope(scopeRevision) || generation != _loadGeneration) {
        return;
      }
      emit(
        state.copyWith(
          loading: false,
          consent: consent,
          memories: memories,
          loadFailed: false,
          clearError: true,
        ),
      );
    } catch (_) {
      if (!_isCurrentScope(scopeRevision) || generation != _loadGeneration) {
        return;
      }
      emit(
        state.copyWith(
          loading: false,
          loadFailed: true,
          errorMessage: S.tryAgainLater,
        ),
      );
    }
  }

  /// Turning memory on starts remembering; turning it off deletes. The switch
  /// is not a mute button, because a memory the customer withdrew must not sit
  /// in a table waiting for them to change their mind.
  Future<void> setMemoryEnabled(bool enabled) {
    final scopeRevision = _scopeRevision;
    return _enqueueMutation(scopeRevision, () async {
      if (!_isCurrentScope(scopeRevision) || !state.signedIn) return;
      await _store.setConsent(memory: enabled);
      if (!_isCurrentScope(scopeRevision)) return;
      emit(
        state.copyWith(
          consent: AssistantMemoryConsent(
            memoryEnabled: enabled,
            webSearchEnabled: state.consent.webSearchEnabled,
            version: 'v1',
          ),
          clearError: true,
        ),
      );
      if (enabled) {
        final memories = await _store.recall(limit: 40);
        if (!_isCurrentScope(scopeRevision)) return;
        emit(state.copyWith(memories: memories, clearError: true));
        return;
      }
      if (!_isCurrentScope(scopeRevision)) return;
      await _store.erase();
      if (!_isCurrentScope(scopeRevision)) return;
      emit(state.copyWith(memories: const [], erased: true, clearError: true));
    });
  }

  /// Letting the assistant read outside the shop. Its own switch, because a
  /// customer may want the bot to remember them and still not want it browsing
  /// the internet on their behalf — and the other way round.
  Future<void> setWebSearchEnabled(bool enabled) {
    final scopeRevision = _scopeRevision;
    return _enqueueMutation(scopeRevision, () async {
      if (!_isCurrentScope(scopeRevision) || !state.signedIn) return;
      await _store.setConsent(
        memory: state.consent.memoryEnabled,
        webSearch: enabled,
      );
      if (!_isCurrentScope(scopeRevision)) return;
      emit(
        state.copyWith(
          consent: AssistantMemoryConsent(
            memoryEnabled: state.consent.memoryEnabled,
            webSearchEnabled: enabled,
            version: 'v1',
          ),
          clearError: true,
        ),
      );
    });
  }

  Future<void> forget(AssistantMemoryItem item) {
    final scopeRevision = _scopeRevision;
    return _enqueueMutation(scopeRevision, () async {
      if (!_isCurrentScope(scopeRevision) || !state.signedIn) return;
      await _store.forget(id: item.id);
      if (!_isCurrentScope(scopeRevision)) return;
      emit(
        state.copyWith(
          memories: state.memories.where((m) => m.id != item.id).toList(),
          clearError: true,
        ),
      );
    });
  }

  Future<void> eraseAll() {
    final scopeRevision = _scopeRevision;
    return _enqueueMutation(scopeRevision, () async {
      if (!_isCurrentScope(scopeRevision) || !state.signedIn) return;
      await _store.erase();
      if (!_isCurrentScope(scopeRevision)) return;
      emit(state.copyWith(memories: const [], erased: true, clearError: true));
    });
  }

  /// Consent updates and deletion form one ordered privacy operation. Running
  /// a later opt-in while an earlier opt-out is still erasing could otherwise
  /// leave the database in the opposite state from the last user choice.
  Future<void> _enqueueMutation(
    int scopeRevision,
    Future<void> Function() operation,
  ) {
    final run = _pendingMutation.then((_) async {
      if (!_isCurrentScope(scopeRevision)) return;
      ++_loadGeneration;
      try {
        await operation();
      } catch (_) {
        if (_isCurrentScope(scopeRevision)) {
          emit(state.copyWith(errorMessage: S.tryAgainLater));
        }
      }
    });
    _pendingMutation = run.then<void>((_) {}, onError: (_, _) {});
    return run;
  }
}
