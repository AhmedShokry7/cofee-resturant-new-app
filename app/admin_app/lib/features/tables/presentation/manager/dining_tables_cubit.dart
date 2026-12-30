import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/core/services/supabase_service.dart';

import 'package:admin_app/core/models/dining_enums.dart';
import 'package:admin_app/features/tables/di/tables_dependencies.dart';
import 'package:admin_app/features/tables/domain/entities/dining_reservation_draft.dart';
import 'package:admin_app/features/tables/domain/entities/dining_floor_element_position.dart';
import 'package:admin_app/features/tables/domain/entities/dining_table_draft.dart';
import 'package:admin_app/features/tables/domain/repositories/dining_table_repository.dart';
import 'package:admin_app/features/tables/domain/usecases/delete_table.dart';
import 'package:admin_app/features/tables/domain/usecases/load_overview.dart';
import 'package:admin_app/features/tables/domain/usecases/save_reservation.dart';
import 'package:admin_app/features/tables/domain/usecases/save_table.dart';
import 'package:admin_app/features/tables/domain/usecases/set_reservation_status.dart';
import 'package:admin_app/features/tables/domain/usecases/set_table_active.dart';
import 'package:admin_app/features/tables/presentation/manager/dining_tables_state.dart';

/// The dining floor for one branch: tables, live statuses and bookings.
class DiningTablesCubit extends Cubit<DiningTablesState> {
  DiningTablesCubit({DiningTableRepository? repository})
    : this._withUseCases(repository ?? TablesDependencies.repository);

  DiningTablesCubit._withUseCases(DiningTableRepository repository)
    : _repository = repository,
      _loadOverview = LoadOverviewUseCase(repository),
      _saveTable = SaveTableUseCase(repository),
      _setTableActive = SetTableActiveUseCase(repository),
      _deleteTable = DeleteTableUseCase(repository),
      _saveReservation = SaveReservationUseCase(repository),
      _setReservationStatus = SetReservationStatusUseCase(repository),
      super(const DiningTablesState());

  final DiningTableRepository _repository;
  final LoadOverviewUseCase _loadOverview;
  final SaveTableUseCase _saveTable;
  final SetTableActiveUseCase _setTableActive;
  final DeleteTableUseCase _deleteTable;
  final SaveReservationUseCase _saveReservation;
  final SetReservationStatusUseCase _setReservationStatus;
  int _requestId = 0;

  Future<void> load() async {
    if (state.isLoading) return;
    await _fetch(first: true);
  }

  Future<void> refresh() async {
    if (state.isLoading) return;
    await _fetch();
  }

  /// Loads the event inbox with only the RPCs that page needs. The full floor
  /// loader also requests table images, layout, and reservation inbox data;
  /// any one of those optional floor features must not hide event requests.
  Future<void> loadEventRequests() async {
    await _fetchEventRequests(first: true);
  }

  Future<void> refreshEventRequests() async {
    if (state.isLoading) return;
    await _fetchEventRequests(
      first:
          state.status == DiningStatus.initial ||
          (state.isFailure && !state.hasData),
    );
  }

  Future<void> setBranch(String branchId) async {
    if (branchId == state.branchId) return;
    if (!state.branches.any((branch) => branch.id == branchId)) return;
    emit(state.copyWith(branchId: branchId));
    await _fetch(first: true);
  }

  void updateSearch(String value) {
    final normalized = value.trim();
    if (normalized == state.search) return;
    emit(state.copyWith(search: normalized));
  }

  void setArea(DiningArea? area) {
    if (area == state.area) return;
    emit(state.copyWith(area: area, clearArea: area == null));
  }

  void setView(DiningView view) {
    if (view == state.view) return;
    emit(state.copyWith(view: view));
  }

  void clearFilters() {
    if (!state.hasActiveFilters) return;
    emit(state.copyWith(search: '', clearArea: true));
  }

  Future<DiningTableSaveOutcome> saveTable(DiningTableDraft draft) async {
    final outcome = await _saveTable(draft);
    if (outcome == DiningTableSaveOutcome.saved) await _fetch();
    return outcome;
  }

  Future<DiningTableMutationOutcome> setTableLayoutPosition(
    String tableId,
    double x,
    double y,
  ) async {
    final outcome = await _repository.setTableLayoutPosition(tableId, x, y);
    if (outcome == DiningTableMutationOutcome.success) await _fetch();
    return outcome;
  }

  Future<DiningTableMutationOutcome> saveDiningFloorLayout(
    String branchId,
    Map<String, DiningFloorElementPosition> tablePositions,
    Map<String, DiningFloorElementPosition> elementPositions,
  ) async {
    final outcome = await _repository.saveDiningFloorLayout(
      branchId,
      tablePositions,
      elementPositions,
    );
    if (outcome == DiningTableMutationOutcome.success &&
        branchId == state.branchId) {
      final updatedTables = state.tables
          .map((table) {
            final position = tablePositions[table.id];
            return position == null
                ? table
                : table.copyWith(layoutX: position.x, layoutY: position.y);
          })
          .toList(growable: false);
      final updatedElements = Map<String, DiningFloorElementPosition>.of(
        state.floorElementPositions,
      )..addAll(elementPositions);
      emit(
        state.copyWith(
          tables: updatedTables,
          floorElementPositions: updatedElements,
        ),
      );
    }
    return outcome;
  }

  Future<DiningTableMutationOutcome> setTableActive(
    String tableId,
    bool active,
  ) async {
    final outcome = await _setTableActive(tableId, active);
    if (outcome == DiningTableMutationOutcome.success) await _fetch();
    return outcome;
  }

  Future<DiningTableMutationOutcome> deleteTable(String tableId) async {
    final outcome = await _deleteTable(tableId);
    if (outcome == DiningTableMutationOutcome.success) await _fetch();
    return outcome;
  }

  Future<DiningReservationSaveOutcome> saveReservation(
    DiningReservationDraft draft,
  ) async {
    final outcome = await _saveReservation(draft);
    if (outcome == DiningReservationSaveOutcome.saved) await _fetch();
    return outcome;
  }

  Future<DiningReservationStatusOutcome> setReservationStatus(
    String reservationId,
    DiningReservationStatus status,
  ) async {
    final outcome = await _setReservationStatus(reservationId, status.value);
    if (outcome == DiningReservationStatusOutcome.success) await _fetch();
    return outcome;
  }

  Future<CustomerReservationReviewOutcome> reviewCustomerReservation({
    required String reservationId,
    required bool accept,
    String? tableId,
  }) async {
    final outcome = await _repository.reviewCustomerReservation(
      reservationId: reservationId,
      accept: accept,
      tableId: tableId,
    );
    if (outcome == CustomerReservationReviewOutcome.success) await _fetch();
    return outcome;
  }

  Future<void> _fetch({bool first = false}) async {
    final request = ++_requestId;
    if (first) {
      emit(
        state.copyWith(
          status: DiningStatus.loading,
          isRefreshing: false,
          clearLoadFailure: true,
        ),
      );
    } else {
      emit(state.copyWith(isRefreshing: true, clearLoadFailure: true));
    }

    try {
      final overview = await _loadOverview(branchId: state.branchId);
      if (isClosed || request != _requestId) return;
      var eventRequests = state.eventRequests;
      var eventRequestsLoadFailed = false;
      try {
        final rows = await SupabaseService.client.rpc(
          'admin_list_customer_event_requests',
          // On the first load state.branchId is null; the overview resolves
          // the staff's default branch. Use that resolved id or the RPC rejects
          // the request and the catch below makes the list look empty.
          params: {'p_branch_id': overview.branchId},
        );
        eventRequests = (rows as List? ?? const [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
      } catch (_) {
        // Keep the floor usable, but let the event-request screen distinguish
        // a failed RPC from a genuinely empty inbox.
        eventRequestsLoadFailed = true;
      }
      if (isClosed || request != _requestId) return;

      emit(
        state.copyWith(
          status: DiningStatus.ready,
          tables: overview.tables,
          reservations: overview.reservations,
          eventRequests: eventRequests,
          eventRequestsLoadFailed: eventRequestsLoadFailed,
          customerReservationsLoadFailed:
              overview.customerReservationsLoadFailed,
          floorElementPositions: overview.floorElementPositions,
          branches: overview.branches,
          metrics: overview.metrics,
          branchId: overview.branchId,
          isRefreshing: false,
          clearLoadFailure: true,
        ),
      );
    } on DiningLoadException catch (error) {
      _failFetch(request, error.failure);
    } catch (_) {
      _failFetch(request, DiningLoadFailure.failed);
    }
  }

  Future<void> _fetchEventRequests({bool first = false}) async {
    final request = ++_requestId;
    if (first) {
      emit(
        state.copyWith(
          status: DiningStatus.loading,
          isRefreshing: false,
          clearLoadFailure: true,
          eventRequestsLoadFailed: false,
        ),
      );
    } else {
      emit(
        state.copyWith(
          isRefreshing: true,
          clearLoadFailure: true,
          eventRequestsLoadFailed: false,
        ),
      );
    }

    try {
      final overview = await _repository.loadOverview(branchId: state.branchId);
      if (overview.branchId == null) {
        throw const DiningLoadException(DiningLoadFailure.noBranch);
      }

      var eventRequests = state.eventRequests;
      var eventRequestsLoadFailed = false;
      try {
        eventRequests = await _repository.loadEventRequests(
          branchId: overview.branchId,
        );
      } catch (_) {
        eventRequestsLoadFailed = true;
      }
      if (isClosed || request != _requestId) return;
      emit(
        state.copyWith(
          status: DiningStatus.ready,
          tables: overview.tables,
          reservations: overview.reservations,
          branches: overview.branches,
          metrics: overview.metrics,
          branchId: overview.branchId,
          floorElementPositions: overview.floorElementPositions,
          customerReservationsLoadFailed:
              overview.customerReservationsLoadFailed,
          eventRequests: eventRequests,
          eventRequestsLoadFailed: eventRequestsLoadFailed,
          isRefreshing: false,
          clearLoadFailure: true,
        ),
      );
    } on DiningLoadException catch (error) {
      _failFetch(request, error.failure);
    } catch (_) {
      _failFetch(request, DiningLoadFailure.failed);
    }
  }

  Future<bool> offerEventRequest({
    required String id,
    required double amount,
    required List<String> spaceIds,
    required DateTime startAt,
    required DateTime endAt,
    String? note,
  }) async {
    try {
      final result = await SupabaseService.client.rpc(
        'admin_offer_customer_event_request_options',
        params: {
          'p_id': id,
          'p_quote_amount': amount,
          'p_space_ids': spaceIds,
          'p_quoted_start_at': startAt.toUtc().toIso8601String(),
          'p_quoted_end_at': endAt.toUtc().toIso8601String(),
          'p_quote_note': note,
        },
      );
      if (result is Map && result['ok'] == true) {
        await _fetchEventRequests();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> rejectEventRequest(String id, String reason) async {
    try {
      final result = await SupabaseService.client.rpc(
        'admin_reject_customer_event_request',
        params: {'p_id': id, 'p_note': reason},
      );
      if (result is Map && result['ok'] == true) {
        await _fetchEventRequests();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteEventRequest(String id) async {
    try {
      final result = await SupabaseService.client.rpc(
        'admin_delete_customer_event_request',
        params: {'p_id': id},
      );
      if (result is Map && result['ok'] == true) {
        await _fetchEventRequests();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  void _failFetch(int request, DiningLoadFailure failure) {
    if (isClosed || request != _requestId) return;
    emit(
      state.copyWith(
        status: state.hasData ? DiningStatus.ready : DiningStatus.failure,
        isRefreshing: false,
        loadFailure: failure,
      ),
    );
  }
}
