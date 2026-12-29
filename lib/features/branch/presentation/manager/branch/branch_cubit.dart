import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/features/branch/data/model/branch_model.dart';
import 'package:new_coffee/features/branch/data/repositories/branch_repository.dart';

part 'branch_state.dart';

/// Remembers the customer's selected branch and reloads it on startup.
///
/// An active saved choice wins over location; the branch of the customer's
/// last purchase is remembered as that saved choice. On first use the nearest
/// real branch is chosen when location — or, from checkout, the customer's
/// address — is available; manual selection stays possible.
class BranchCubit extends Cubit<BranchState> {
  BranchCubit({
    required this._repository,
    this.locate,
    this.currentUserIdProvider,
  }) : super(const BranchState()) {
    if (currentUserIdProvider == null && SupabaseService.isReady) {
      _authSubscription = SupabaseService.client.auth.onAuthStateChange.listen((
        _,
      ) {
        if (_identity != _loadedIdentity) unawaited(load());
      });
    }
    load();
  }

  final BranchRepository _repository;

  final Future<({double latitude, double longitude})?> Function()? locate;
  final String? Function()? currentUserIdProvider;
  StreamSubscription<AuthState>? _authSubscription;
  String? _loadedIdentity;
  String get _identity =>
      (currentUserIdProvider != null
          ? currentUserIdProvider!()
          : (SupabaseService.isReady
                ? SupabaseService.client.auth.currentUser?.id
                : null)) ??
      'guest';
  String _storageKey(String identity) => identity == 'guest'
      ? 'selected_branch_v1'
      : 'selected_branch_v2_$identity';

  Future<String?> _readChoice(String identity) async {
    final saved = await SharedPref.getValue(key: _storageKey(identity));
    if (saved != null || identity == 'guest') return saved;
    // Upgrade the old device preference once, without sharing another account's choice.
    final owner = await SharedPref.getValue(
      key: 'selected_branch_legacy_owner',
    );
    if (owner != null && owner != identity) return null;
    await SharedPref.setValue(
      key: 'selected_branch_legacy_owner',
      value: identity,
    );
    return SharedPref.getValue(key: 'selected_branch_v1');
  }

  Future<void> _remember(String identity, String id) {
    final write = _pendingSelectionWrite
        .catchError((_) {})
        .then(
          (_) => SharedPref.setValue(key: _storageKey(identity), value: id),
        );
    _pendingSelectionWrite = write;
    return write;
  }

  Branch? _nearest(
    List<Branch> branches,
    ({double latitude, double longitude}) position,
  ) {
    if (!position.latitude.isFinite ||
        !position.longitude.isFinite ||
        position.latitude.abs() > 90 ||
        position.longitude.abs() > 180) {
      return null;
    }
    double distance(Branch b) {
      final lat1 = position.latitude * math.pi / 180;
      final lat2 = b.latitude! * math.pi / 180;
      final dlat = lat2 - lat1;
      final dlon = (b.longitude! - position.longitude) * math.pi / 180;
      return math.pow(math.sin(dlat / 2), 2).toDouble() +
          math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dlon / 2), 2);
    }

    final candidates = branches
        .where(
          (b) =>
              b.latitude != null &&
              b.longitude != null &&
              b.latitude!.isFinite &&
              b.longitude!.isFinite &&
              b.latitude!.abs() <= 90 &&
              b.longitude!.abs() <= 180,
        )
        .toList();
    candidates.sort((a, b) => distance(a).compareTo(distance(b)));
    return candidates.firstOrNull;
  }

  @override
  Future<void> close() async {
    ++_loadGeneration;
    await _authSubscription?.cancel();
    return super.close();
  }

  int _loadGeneration = 0;
  Future<void> _pendingSelectionWrite = Future<void>.value();
  Future<void>? _activeLoad;
  Future<void> get settled => _activeLoad ?? Future<void>.value();

  Future<void> load() {
    if (isClosed) return Future<void>.value();
    final active = _activeLoad;
    if (state.isLoading && active != null && _loadedIdentity == _identity) {
      return active;
    }
    late final Future<void> future;
    future = _load().whenComplete(() {
      if (identical(_activeLoad, future)) _activeLoad = null;
    });
    _activeLoad = future;
    return future;
  }

  Future<void> _load() async {
    if (isClosed) return;
    final generation = ++_loadGeneration;
    final identity = _identity;
    _loadedIdentity = identity;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      // The remembered choice and the list of branches are independent reads,
      // so both are asked for before either is waited on: the start-up wait is
      // the longer of the two instead of their sum.
      final branchesFuture = _repository.activeBranches();
      final storedFuture = _pendingSelectionWrite.then(
        (_) => _readChoice(identity),
      );
      final branches = await branchesFuture;
      final storedId = await storedFuture;
      Branch? selected;
      if (storedId != null && storedId.isNotEmpty) {
        for (final branch in branches) {
          if (branch.id == storedId) selected = branch;
        }
      }
      selected ??= branches.length == 1 ? branches.single : null;
      if (selected == null && locate != null && branches.isNotEmpty) {
        if (isClosed || generation != _loadGeneration) return;
        emit(
          state.copyWith(
            branches: branches,
            clearSelected: true,
            isLoading: false,
          ),
        );
        try {
          final position = await locate!().timeout(const Duration(seconds: 10));
          if (position != null) selected = _nearest(branches, position);
        } catch (_) {
          /* Location unavailable: keep the real branches selectable. */
        }
      }
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(
          branches: branches,
          selected: selected,
          clearSelected: selected == null,
          isLoading: false,
        ),
      );
      if (selected != null) {
        try {
          // Also completes the v1 -> account-scoped upgrade when the choice
          // was already valid, before a later guest choice can change v1.
          await _remember(identity, selected.id);
        } catch (_) {
          // The one-branch choice still applies for this session if storage fails.
        }
      }
    } catch (error, stackTrace) {
      if (isClosed || generation != _loadGeneration) return;
      emit(state.copyWith(isLoading: false, error: S.couldNotLoadBranches));
      addError(error, stackTrace);
    }
  }

  Future<void> select(Branch? branch) async {
    if (isClosed) return;
    // A user choice supersedes any startup/refresh read that began before it.
    ++_loadGeneration;
    emit(
      state.copyWith(
        selected: branch,
        clearSelected: branch == null,
        isLoading: false,
        clearError: true,
      ),
    );
    await _remember(_identity, branch?.id ?? '');
  }

  Branch? _branchById(String id) {
    for (final branch in state.branches) {
      if (branch.id == id) return branch;
    }
    return null;
  }

  /// Chooses the branch nearest the given coordinates — the customer's
  /// address, as used by the first-time checkout selection — but only when
  /// no branch is selected yet. A manual choice, the remembered choice from
  /// [load], and the branch of the customer's last purchase (remembered via
  /// [rememberBranchById]) all win over this automatic pick.
  Future<void> selectNearestBranchTo(
    double? latitude,
    double? longitude,
  ) async {
    if (isClosed || state.selected != null) return;
    if (latitude == null || longitude == null) return;
    var branches = state.branches;
    if (branches.isEmpty) {
      await load();
      if (isClosed || state.selected != null) return;
      branches = state.branches;
    }
    final nearest = _nearest(
      branches,
      (latitude: latitude, longitude: longitude),
    );
    if (nearest != null) await select(nearest);
  }

  /// Remembers [branchId] as the branch of the customer's last purchase,
  /// through the same persisted choice a manual selection uses, so the next
  /// launch and the next checkout start from it (see the saved-choice path
  /// in [load]).
  Future<void> rememberBranchById(String? branchId) async {
    if (isClosed) return;
    final id = branchId?.trim() ?? '';
    if (id.isEmpty) return;
    var branch = _branchById(id);
    if (branch == null) {
      await load();
      if (isClosed) return;
      branch = _branchById(id);
    }
    if (branch == null) return;
    if (state.selected?.id == branch.id) {
      await _remember(_identity, branch.id);
      return;
    }
    await select(branch);
  }
}
