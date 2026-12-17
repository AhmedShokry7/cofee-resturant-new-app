import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/customer_bundles/data/model/customer_bundle.dart';
import 'package:new_coffee/features/customer_bundles/data/repositories/customer_bundle_repository.dart';
import 'package:new_coffee/features/customer_bundles/presentation/manager/customer_bundles_state.dart';

class CustomerBundlesCubit extends Cubit<CustomerBundlesState> {
  CustomerBundlesCubit(this._repo) : super(const CustomerBundlesState());

  final CustomerBundleRepository _repo;
  int _loadGeneration = 0;

  Future<void> load() async {
    if (isClosed) return;
    final generation = ++_loadGeneration;
    emit(state.copyWith(status: CustomerBundlesStatus.loading, error: null));
    try {
      final bundles = await _repo.listMyBundles();
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(status: CustomerBundlesStatus.loaded, bundles: bundles),
      );
    } catch (_) {
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(
          status: CustomerBundlesStatus.failure,
          error: S.issueRetry,
        ),
      );
    }
  }

  Future<void> delete(String id) async {
    if (isClosed) return;
    try {
      await _repo.deleteBundle(id);
      await load();
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(error: S.issueRetry));
    }
  }

  Future<void> duplicate(String id) async {
    if (isClosed) return;
    try {
      await _repo.duplicateBundle(id);
      await load();
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(error: S.issueRetry));
    }
  }

  Future<void> toggleFavorite(CustomerBundle b) async {
    if (isClosed) return;
    try {
      await _repo.updateBundle(
        id: b.id,
        name: b.name,
        description: b.description,
        isFavorite: !b.isFavorite,
      );
      await load();
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(error: S.issueRetry));
    }
  }
}
