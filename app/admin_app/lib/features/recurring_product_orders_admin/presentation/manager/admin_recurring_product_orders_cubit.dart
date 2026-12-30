import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/features/recurring_product_orders_admin/data/repositories/admin_recurring_product_order_repository.dart';
import 'package:admin_app/features/recurring_product_orders_admin/domain/entities/admin_recurring_product_schedule.dart';

class AdminRecurringProductOrdersState {
  const AdminRecurringProductOrdersState({
    this.isLoading = false,
    this.branches = const [],
    this.page,
    this.error,
  });

  final bool isLoading;
  final List<Map<String, dynamic>> branches;
  final AdminRecurringProductSchedulePage? page;
  final String? error;

  bool get hasSchedules => page?.items.isNotEmpty == true;

  AdminRecurringProductOrdersState copyWith({
    bool? isLoading,
    List<Map<String, dynamic>>? branches,
    AdminRecurringProductSchedulePage? page,
    String? error,
    bool clearError = false,
  }) => AdminRecurringProductOrdersState(
    isLoading: isLoading ?? this.isLoading,
    branches: branches ?? this.branches,
    page: page ?? this.page,
    error: clearError ? null : error ?? this.error,
  );
}

class AdminRecurringProductOrdersCubit
    extends Cubit<AdminRecurringProductOrdersState> {
  AdminRecurringProductOrdersCubit(this._repository)
    : super(const AdminRecurringProductOrdersState());

  final AdminRecurringProductOrderRepository _repository;
  int _generation = 0;

  Future<void> load({
    String? search,
    String? branchId,
    String? status,
    DateTime? from,
    DateTime? to,
    int limit = 25,
    int offset = 0,
  }) async {
    final generation = ++_generation;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final branches = state.branches.isEmpty
          ? await _repository.branches()
          : state.branches;
      final page = await _repository.list(
        search: search,
        branchId: branchId,
        status: status,
        from: from,
        to: to,
        limit: limit,
        offset: offset,
      );
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          isLoading: false,
          branches: branches,
          page: page,
          clearError: true,
        ),
      );
    } catch (_) {
      if (isClosed || generation != _generation) return;
      emit(state.copyWith(isLoading: false, error: 'load'));
    }
  }

  Future<bool> setStatus({
    required String id,
    required String status,
    String? search,
    String? branchId,
    String? statusFilter,
    DateTime? from,
    DateTime? to,
    int limit = 25,
    int offset = 0,
  }) async {
    try {
      final updated = await _repository.setStatus(id, status);
      if (!updated) return false;
      await load(
        search: search,
        branchId: branchId,
        status: statusFilter,
        from: from,
        to: to,
        limit: limit,
        offset: offset,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
