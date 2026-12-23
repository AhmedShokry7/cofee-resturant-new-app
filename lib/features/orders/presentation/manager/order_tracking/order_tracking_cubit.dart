import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/features/orders/data/order_tracking_realtime_feed.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';

part 'order_tracking_state.dart';

/// Reads the status history of one order for the tracking screen.
///
/// The page used to keep the `Future<List<OrderStatusEvent>>` in its own state
/// and hand it to a `FutureBuilder`, which put a repository call inside a
/// widget and left a failed read with no way to retry.
class OrderTrackingCubit extends Cubit<OrderTrackingState> {
  OrderTrackingCubit({required this._repository, required this._orderId})
    : super(const OrderTrackingState());

  final OrdersRepository _repository;
  final String _orderId;
  OrderTrackingLiveUpdates? _liveUpdates;
  int _readGeneration = 0;

  void startLiveUpdates(OrderTrackingLiveUpdates liveUpdates) {
    if (isClosed || _liveUpdates != null) return;
    _liveUpdates = liveUpdates;
    liveUpdates.start(onChanged: refresh, onIdentityChanged: _identityChanged);
  }

  Future<void> load() async {
    await _readHistory(clearOnStart: true);
  }

  /// Refreshes the timeline while retaining its last successful history.
  Future<void> refresh() async {
    await _readHistory(clearOnStart: false);
  }

  Future<void> _readHistory({required bool clearOnStart}) async {
    final generation = ++_readGeneration;
    final hasHistory = state.events != null;
    emit(
      state.copyWith(
        isLoading: clearOnStart || !hasHistory,
        failed: false,
        clearEvents: clearOnStart,
      ),
    );
    try {
      final events = await _repository.orderHistory(_orderId);
      if (isClosed || generation != _readGeneration) return;
      emit(state.copyWith(events: events, isLoading: false, failed: false));
    } catch (_) {
      if (isClosed || generation != _readGeneration) return;
      // The provider's text is English and technical, and the screen has a
      // retry to offer, so the state only records that the read failed.
      emit(
        state.copyWith(
          isLoading: false,
          failed: !hasHistory,
          clearEvents: false,
        ),
      );
    }
  }

  void _identityChanged() {
    if (isClosed) return;
    _readGeneration++;
    emit(const OrderTrackingState(isLoading: false, failed: true));
  }

  @override
  Future<void> close() async {
    final liveUpdates = _liveUpdates;
    _liveUpdates = null;
    await liveUpdates?.dispose();
    return super.close();
  }
}
