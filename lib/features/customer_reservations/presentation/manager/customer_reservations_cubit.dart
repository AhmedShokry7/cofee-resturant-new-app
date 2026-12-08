import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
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
      final reservationsFuture = _repo.listMine();
      final eventsFuture = _repo.listMyEventRequests();
      final items = await reservationsFuture;
      if (isClosed || generation != _loadGeneration) return;
      final events = await eventsFuture;
      if (isClosed || generation != _loadGeneration) return;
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
              'quote_expired' =>
                'انتهت صلاحية عرض السعر. اطلب عرضاً جديداً من الفرع.',
              'space_busy' || 'space_unavailable' => 'لم يعد المكان متاحاً في هذا الوقت. تواصل مع الفرع لتعديل العرض.',
              'space_capacity_changed' =>
                'تغيرت سعة المكان، تواصل مع الفرع لتعديل العرض.',
              _ => 'تعذر تنفيذ ردك على العرض حالياً.',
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
