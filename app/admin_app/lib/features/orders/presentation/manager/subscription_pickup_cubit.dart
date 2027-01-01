import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/features/orders/data/repositories/subscription_pickup_repository.dart';
import 'package:admin_app/features/orders/domain/entities/admin_subscription_pickup.dart';

class AdminSubscriptionPickupState {
  const AdminSubscriptionPickupState({
    this.items = const [],
    this.loading = false,
    this.busy = const {},
    this.openCount = 0,
    this.error,
  });
  final List<AdminSubscriptionPickup> items;
  final bool loading;
  final Set<String> busy;
  final String? error;

  /// Bounded by the queue page size; 100 is displayed as 100+.
  final int openCount;
}

class AdminSubscriptionPickupCubit extends Cubit<AdminSubscriptionPickupState> {
  AdminSubscriptionPickupCubit({
    this.repository = const AdminSubscriptionPickupRepository(),
  }) : super(const AdminSubscriptionPickupState());
  final AdminSubscriptionPickupRepository repository;
  PostgresChangesFeed? _feed;
  Future<void>? _loading;
  bool _queued = false;
  int _filterGeneration = 0;
  String? branchId, status;
  void startLiveUpdates() {
    if (_feed != null || !SupabaseService.isReady) return;
    _feed = PostgresChangesFeed(
      tables: const [RealtimeTable('public', 'subscription_pickup_requests')],
      channelPrefix: 'admin-subscription-pickups',
    );
    _feed!.start(() {
      unawaited(load());
    });
  }

  Future<void> setFilters({String? branch, String? requestStatus}) {
    branchId = branch;
    status = requestStatus;
    ++_filterGeneration;
    return load();
  }

  Future<void> load() {
    if (isClosed) return Future.value();
    _queued = true;
    final running = _loading;
    if (running != null) return running;
    final next = _drain();
    _loading = next;
    return next.whenComplete(() {
      if (identical(_loading, next)) _loading = null;
    });
  }

  Future<void> _drain() async {
    while (_queued && !isClosed) {
      _queued = false;
      final generation = _filterGeneration;
      emit(
        AdminSubscriptionPickupState(
          items: state.items,
          loading: true,
          busy: state.busy,
          openCount: state.openCount,
        ),
      );
      try {
        final branch = branchId, filter = status;
        final pages = await Future.wait([
          repository.list(branchId: branch, status: filter),
          if (filter != null) repository.list(branchId: branch),
        ]);
        final data = pages.first;
        final all = pages.last;
        if (isClosed) return;
        if (generation == _filterGeneration) {
          emit(
            AdminSubscriptionPickupState(
              items: data,
              busy: state.busy,
              openCount: all.where((request) => request.isOpen).length,
            ),
          );
        }
      } catch (_) {
        if (!isClosed && generation == _filterGeneration) {
          emit(
            AdminSubscriptionPickupState(
              items: state.items,
              busy: state.busy,
              openCount: state.openCount,
              error: S.subscriptionPickupError,
            ),
          );
        }
      }
    }
  }

  Future<bool> update(
    AdminSubscriptionPickup request,
    String next, {
    String? code,
  }) async {
    if (isClosed || state.busy.contains(request.id)) return false;
    emit(
      AdminSubscriptionPickupState(
        items: state.items,
        loading: state.loading,
        busy: {...state.busy, request.id},
        openCount: state.openCount,
      ),
    );
    var success = false;
    try {
      final updated = await repository.update(
        request.id,
        next,
        pickupCode: code == null ? null : _pickupCodeForServer(code),
      );
      if (isClosed) return false;
      emit(
        AdminSubscriptionPickupState(
          items: [
            for (final item in state.items)
              item.id == updated.id ? updated : item,
          ],
          busy: {...state.busy}..remove(request.id),
          openCount: state.openCount,
        ),
      );
      success = true;
    } catch (error) {
      if (!isClosed) {
        emit(
          AdminSubscriptionPickupState(
            items: state.items,
            busy: {...state.busy}..remove(request.id),
            openCount: state.openCount,
            error:
                error is PostgrestException &&
                    error.message == 'invalid pickup code'
                ? S.subscriptionPickupWrongCode
                : S.subscriptionPickupError,
          ),
        );
      }
    }
    if (success) await load();
    return success;
  }

  @override
  Future<void> close() async {
    await _feed?.dispose();
    _feed = null;
    await super.close();
  }
}

String _pickupCodeForServer(String input) {
  final digits = input.trim();
  if (RegExp(r'^\d{10}$').hasMatch(digits)) {
    final value = int.tryParse(digits);
    if (value != null && value <= 0xffffffff) {
      return value.toRadixString(16).padLeft(8, '0').toUpperCase();
    }
  }
  return digits.toUpperCase();
}
