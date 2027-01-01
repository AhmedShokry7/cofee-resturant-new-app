import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';

import 'package:admin_app/features/kitchen/domain/entities/admin_kitchen_filters.dart';
import 'package:admin_app/features/kitchen/domain/entities/admin_kitchen_metrics.dart';
import 'package:admin_app/features/kitchen/domain/entities/admin_kitchen_ticket.dart';
import 'package:admin_app/features/kitchen/di/kitchen_dependencies.dart';
import 'package:admin_app/features/kitchen/domain/repositories/kitchen_repository.dart';
import 'package:admin_app/features/kitchen/domain/usecases/load_board.dart';
import 'package:admin_app/features/kitchen/domain/usecases/load_filters.dart';
import 'package:admin_app/features/kitchen/domain/usecases/load_metrics.dart';
import 'package:admin_app/features/kitchen/domain/usecases/mark_tickets_viewed.dart';
import 'package:admin_app/features/kitchen/domain/usecases/set_item_status.dart';
import 'package:admin_app/features/kitchen/domain/usecases/set_ticket_status.dart';
import 'package:admin_app/features/kitchen/data/services/kitchen_realtime_feed.dart';
import 'package:admin_app/features/kitchen/presentation/manager/admin_kitchen_state.dart';

class AdminKitchenCubit extends Cubit<AdminKitchenState> {
  AdminKitchenCubit({
    KitchenRepository? repository,
    KitchenRealtimeFeed? realtimeFeed,
    DateTime Function()? clock,
  }) : this._withUseCases(
         repository ?? KitchenDependencies.repository,
         realtimeFeed,
         clock,
       );

  AdminKitchenCubit._withUseCases(
    KitchenRepository repository,
    KitchenRealtimeFeed? realtimeFeed,
    DateTime Function()? clock,
  ) : _loadBoard = LoadBoardUseCase(repository),
      _loadMetrics = LoadMetricsUseCase(repository),
      _loadFilters = LoadFiltersUseCase(repository),
      _setTicketStatus = SetTicketStatusUseCase(repository),
      _setItemStatus = SetItemStatusUseCase(repository),
      _markTicketsViewed = MarkTicketsViewedUseCase(repository),
      _realtimeFeed = realtimeFeed ?? KitchenRealtimeFeed(),
      _clock = clock ?? DateTime.now,
      super(AdminKitchenState(now: (clock ?? DateTime.now)()));

  final LoadBoardUseCase _loadBoard;
  final LoadMetricsUseCase _loadMetrics;
  final LoadFiltersUseCase _loadFilters;
  final SetTicketStatusUseCase _setTicketStatus;
  final SetItemStatusUseCase _setItemStatus;
  final MarkTicketsViewedUseCase _markTicketsViewed;
  final KitchenRealtimeFeed _realtimeFeed;
  final DateTime Function() _clock;

  Timer? _searchTimer;
  int _requestId = 0;
  bool _liveStarted = false;
  bool _isShown = true;
  bool _liveRefreshInFlight = false;
  bool _liveRefreshPending = false;

  Future<void> load() async {
    if (state.isLoading) return;
    await _fetch(withSummary: true, first: true);
  }

  Future<void> refresh() => _fetch(withSummary: true);

  /// A quiet, coalesced reconciliation after realtime events or reconnects.
  /// Multiple event bursts during a request produce at most one follow-up read.
  Future<void> refreshLive() async {
    if (isClosed) return;
    if (_liveRefreshInFlight) {
      _liveRefreshPending = true;
      return;
    }
    _liveRefreshInFlight = true;
    try {
      do {
        _liveRefreshPending = false;
        await _fetch(withSummary: true, silent: true);
      } while (_liveRefreshPending && !isClosed);
    } finally {
      _liveRefreshInFlight = false;
    }
  }

  /// The shell keeps a left page mounted, so the board learns when it is hidden.
  /// A hidden board keeps its data fresh but stamps nothing; showing it again
  /// stamps the tickets it already holds, since they are now on screen.
  void setShown(bool shown) {
    if (isClosed || shown == _isShown) return;
    _isShown = shown;
    if (shown) {
      tick();
      _stampShownTickets(state.tickets);
    }
  }

  void startLiveUpdates() {
    if (_liveStarted) return;
    _liveStarted = true;
    _realtimeFeed.onStatusChanged = updateRealtimeStatus;
    _realtimeFeed.start(_onRealtimeChange);
  }

  void _onRealtimeChange() {
    if (isClosed) return;
    refreshLive();
  }

  void updateRealtimeStatus(RealtimeFeedStatus status) {
    if (isClosed) return;
    emit(state.copyWith(realtimeStatus: status));
  }

  /// Reconciles missed changes when the app returns to the foreground.
  Future<void> reconcileOnResume() => refreshLive();

  /// Moves the live elapsed timers forward; the page calls it every 30 s.
  void tick() {
    if (isClosed || !_isShown) return;
    emit(state.copyWith(now: _clock()));
  }

  void updateSearch(String value) {
    final normalized = value.trim();
    if (normalized == state.search) return;
    emit(state.copyWith(search: normalized));
    _searchTimer?.cancel();
    if (normalized.isEmpty) {
      _fetch(withSummary: false);
      return;
    }
    _searchTimer = Timer(
      const Duration(milliseconds: 350),
      () => _fetch(withSummary: false),
    );
  }

  void setBranch(String? branchId) {
    if (branchId == state.branchId) return;
    emit(state.copyWith(branchId: branchId, clearBranch: branchId == null));
    _fetch(withSummary: true);
  }

  void clearFilters() {
    _searchTimer?.cancel();
    if (!state.hasActiveFilters) return;
    emit(state.copyWith(search: '', clearBranch: true));
    _fetch(withSummary: true);
  }

  Future<KitchenMutationOutcome> setTicketStatus(
    String ticketId,
    KitchenTicketStatus status,
  ) async {
    if (state.isTicketBusy(ticketId)) {
      return KitchenMutationOutcome.failed;
    }
    _setTicketBusy(ticketId, true);
    final outcome = await _setTicketStatus(ticketId, status);
    _setTicketBusy(ticketId, false);
    if (outcome == KitchenMutationOutcome.success) await refreshLive();
    return outcome;
  }

  Future<KitchenMutationOutcome> setItemStatus(
    String itemId,
    KitchenItemStatus status,
  ) async {
    if (state.isItemBusy(itemId)) {
      return KitchenMutationOutcome.failed;
    }
    _setItemBusy(itemId, true);
    final outcome = await _setItemStatus(itemId, status);
    _setItemBusy(itemId, false);
    if (outcome == KitchenMutationOutcome.success) await refreshLive();
    return outcome;
  }

  void _setTicketBusy(String id, bool busy) {
    if (isClosed) return;
    final ids = Set<String>.of(state.busyTicketIds);
    if (busy) {
      ids.add(id);
    } else {
      ids.remove(id);
    }
    emit(state.copyWith(busyTicketIds: ids));
  }

  void _setItemBusy(String id, bool busy) {
    if (isClosed) return;
    final ids = Set<String>.of(state.busyItemIds);
    if (busy) {
      ids.add(id);
    } else {
      ids.remove(id);
    }
    emit(state.copyWith(busyItemIds: ids));
  }

  Future<void> _fetch({
    required bool withSummary,
    bool first = false,
    bool silent = false,
  }) async {
    final request = ++_requestId;
    if (first) {
      emit(
        state.copyWith(
          status: AdminKitchenStatus.loading,
          clearLoadFailure: true,
          isRefreshing: false,
        ),
      );
    } else if (!silent) {
      emit(state.copyWith(isRefreshing: true, clearLoadFailure: true));
    }

    final boardFuture = _loadBoard(
      search: state.search,
      branchId: state.branchId,
    );
    final metricsFuture = withSummary
        ? _loadMetricsSafely()
        : Future<AdminKitchenMetrics?>.value(null);
    final filtersFuture = withSummary
        ? _loadFiltersSafely()
        : Future<AdminKitchenFilters?>.value(null);

    KitchenLoadFailure? loadFailure;
    var board = const AdminKitchenBoard();
    try {
      board = await boardFuture;
    } on KitchenLoadException catch (error) {
      loadFailure = error.failure;
    } catch (_) {
      loadFailure = KitchenLoadFailure.failed;
    }
    final metrics = await metricsFuture;
    final filters = await filtersFuture;
    if (isClosed || request != _requestId) return;

    if (loadFailure != null) {
      emit(
        state.copyWith(
          status: state.lastUpdatedAt != null
              ? AdminKitchenStatus.ready
              : AdminKitchenStatus.failure,
          metrics: metrics,
          filters: filters,
          isRefreshing: false,
          loadFailure: loadFailure,
        ),
      );
      return;
    }

    final now = _clock();
    emit(
      state.copyWith(
        status: AdminKitchenStatus.ready,
        tickets: board.tickets,
        total: board.total,
        metrics: metrics,
        filters: filters,
        isRefreshing: false,
        lastUpdatedAt: now,
        now: now,
        clearLoadFailure: true,
      ),
    );
    if (_isShown) _stampShownTickets(board.tickets);
  }

  /// The board is the kitchen display: a ticket it renders has been shown, so
  /// it stops waiting in the sidebar counter. Changing a ticket status never
  /// calls this, and the database stamps a ticket only once, so showing the
  /// same ticket again cannot lower the counter a second time.
  void _stampShownTickets(List<AdminKitchenTicket> tickets) {
    final shown = tickets
        .where((ticket) => ticket.status.isActive)
        .map((ticket) => ticket.id)
        .toList(growable: false);
    if (shown.isEmpty) return;
    unawaited(_markTicketsViewed(shown));
  }

  Future<AdminKitchenMetrics?> _loadMetricsSafely() async {
    try {
      return await _loadMetrics(branchId: state.branchId);
    } catch (_) {
      return null;
    }
  }

  Future<AdminKitchenFilters?> _loadFiltersSafely() async {
    try {
      return await _loadFilters();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> close() async {
    _searchTimer?.cancel();
    _liveStarted = false;
    await _realtimeFeed.dispose();
    return super.close();
  }
}
