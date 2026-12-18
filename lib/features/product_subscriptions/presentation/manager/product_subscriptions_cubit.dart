import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/features/product_subscriptions/data/repositories/product_subscription_repository.dart';

import 'product_subscriptions_state.dart';

class ProductSubscriptionsCubit extends Cubit<ProductSubscriptionsState> {
  ProductSubscriptionsCubit(this._repo)
    : super(const ProductSubscriptionsState());

  final ProductSubscriptionRepository _repo;
  int _loadGeneration = 0;

  Future<void> load() async {
    if (isClosed) return;
    final generation = ++_loadGeneration;
    emit(
      state.copyWith(
        status: ProductSubscriptionsStatus.loading,
        clearError: true,
      ),
    );
    try {
      final items = await _repo.listMine();
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(
          status: ProductSubscriptionsStatus.loaded,
          items: items,
          clearError: true,
        ),
      );
    } catch (_) {
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(
          status: ProductSubscriptionsStatus.failure,
          error: ProductSubscriptionsError.load,
        ),
      );
    }
  }

  Future<void> pause(String id) => _runAction(() => _repo.pause(id));

  Future<void> resume(String id) => _runAction(() => _repo.resume(id));

  Future<void> cancel(String id) => _runAction(() => _repo.cancel(id));

  Future<void> _runAction(Future<void> Function() action) async {
    if (isClosed) return;
    emit(state.copyWith(clearError: true));
    try {
      await action();
      if (isClosed) return;
      await load();
    } catch (_) {
      if (!isClosed) {
        emit(state.copyWith(error: ProductSubscriptionsError.action));
      }
    }
  }

  Future<void> skipRun(String runId) async {
    if (isClosed) return;
    emit(state.copyWith(clearError: true));
    try {
      final skipped = await _repo.skipRun(runId);
      if (isClosed) return;
      if (!skipped) {
        emit(state.copyWith(error: ProductSubscriptionsError.action));
        return;
      }
      await load();
    } catch (_) {
      if (!isClosed) {
        emit(state.copyWith(error: ProductSubscriptionsError.action));
      }
    }
  }
}
