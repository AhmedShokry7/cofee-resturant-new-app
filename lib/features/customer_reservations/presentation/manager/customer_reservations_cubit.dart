import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_event_request.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_reservation.dart';
import 'package:new_coffee/features/customer_reservations/data/repositories/customer_reservation_repository.dart';

import 'customer_reservations_state.dart';

class CustomerReservationsCubit extends Cubit<CustomerReservationsState> {
  CustomerReservationsCubit(this._repo)
    : super(const CustomerReservationsState());
  final CustomerReservationRepository _repo;
  int _loadGeneration = 0;

  String _safeError(Object error) =>
      error is StateError &&
          error.message == S.reservationCancellationWindowClosed
      ? S.reservationCancellationWindowClosed
      : S.issueRetry;

  Future<void> load() async {
    if (isClosed) return;
    final generation = ++_loadGeneration;
    emit(
      state.copyWith(
        status: CustomerReservationsStatus.loading,
        clearError: true,
      ),
    );
    try {
      // Attach error handlers to both concurrent reads immediately. Awaiting
      // the first future before the second left the latter's rejection
      // unobserved whenever both reservation endpoints failed together.
      final results = await Future.wait<Object>([
        _repo.listMine(),
        _repo.listMyEventRequests(),
      ]);
      if (isClosed || generation != _loadGeneration) return;
      final items = results[0] as List<CustomerReservation>;
      final events = results[1] as List<CustomerEventRequest>;
      emit(
        state.copyWith(
          status: CustomerReservationsStatus.loaded,
          items: items,
          eventRequests: events,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(
          status: CustomerReservationsStatus.failure,
          error: _safeError(error),
        ),
      );
    }
  }

  Future<void> cancel(String id) async {
    if (isClosed) return;
    try {
      await _repo.cancel(id);
      await load();
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(error: _safeError(error)));
    }
  }

  Future<void> cancelEventRequest(String id) async {
    if (isClosed) return;
    try {
      final cancelled = await _repo.cancelEventRequest(id);
      if (!cancelled) {
        throw StateError(S.reservationCancellationWindowClosed);
      }
      await load();
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(error: _safeError(error)));
    }
  }

  Future<void> respondToEventQuote(
    String id, {
    required bool accept,
    String? spaceId,
  }) async {
    if (isClosed) return;
    try {
      final result = await _repo.respondToEventQuote(
        id,
        accept: accept,
        spaceId: spaceId,
      );
      if (result['ok'] != true) {
        final reason = '${result['reason'] ?? ''}';
        if (isClosed) return;
        emit(
          state.copyWith(
            error: switch (reason) {
              'quote_expired' => S.quoteExpiredContactBranch,
              'space_busy' || 'space_unavailable' => S.spaceNoLongerAvailable,
              'space_capacity_changed' => S.spaceCapacityChangedMsg,
              _ => S.quoteResponseFailed,
            },
          ),
        );
      }
      await load();
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(error: _safeError(error)));
    }
  }
}
