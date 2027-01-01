import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/features/inventory/di/inventory_dependencies.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_draft.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_filters.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_item.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_material_option.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_metrics.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_stock_movement_draft.dart';
import 'package:admin_app/features/inventory/domain/entities/inventory_category_mutation_outcome.dart';
import 'package:admin_app/features/inventory/domain/entities/inventory_material_save_outcome.dart';
import 'package:admin_app/features/inventory/domain/entities/inventory_movement_outcome.dart';
import 'package:admin_app/features/inventory/domain/entities/inventory_mutation_outcome.dart';
import 'package:admin_app/features/inventory/domain/repositories/inventory_repository.dart';
import 'package:admin_app/features/inventory/domain/usecases/delete_material.dart';
import 'package:admin_app/features/inventory/domain/usecases/load_inventory_filters.dart';
import 'package:admin_app/features/inventory/domain/usecases/load_inventory_metrics.dart';
import 'package:admin_app/features/inventory/domain/usecases/load_inventory_page.dart';
import 'package:admin_app/features/inventory/domain/usecases/record_movement.dart';
import 'package:admin_app/features/inventory/domain/usecases/save_material.dart';
import 'package:admin_app/features/inventory/domain/usecases/search_materials.dart';
import 'package:admin_app/features/inventory/presentation/manager/admin_inventory_state.dart';
import 'package:admin_app/features/inventory/presentation/models/inventory_filters.dart';

class AdminInventoryCubit extends Cubit<AdminInventoryState> {
  AdminInventoryCubit({InventoryRepository? repository})
    : this._withUseCases(repository ?? InventoryDependencies.repository);

  AdminInventoryCubit._withUseCases(InventoryRepository repository)
    : _repository = repository,
      _loadInventoryPage = LoadInventoryPageUseCase(repository),
      _loadInventoryMetrics = LoadInventoryMetricsUseCase(repository),
      _loadInventoryFilters = LoadInventoryFiltersUseCase(repository),
      _searchMaterials = SearchMaterialsUseCase(repository),
      _saveMaterial = SaveMaterialUseCase(repository),
      _deleteMaterial = DeleteMaterialUseCase(repository),
      _recordMovement = RecordMovementUseCase(repository),
      super(const AdminInventoryState());

  final LoadInventoryPageUseCase _loadInventoryPage;
  final LoadInventoryMetricsUseCase _loadInventoryMetrics;
  final LoadInventoryFiltersUseCase _loadInventoryFilters;
  final SearchMaterialsUseCase _searchMaterials;
  final SaveMaterialUseCase _saveMaterial;
  final DeleteMaterialUseCase _deleteMaterial;
  final RecordMovementUseCase _recordMovement;
  Timer? _searchTimer;
  int _requestId = 0;
  bool _isShown = true;

  Future<void> load() async {
    if (isClosed || state.isLoading) return;
    await _fetch(withSummary: true, first: true);
  }

  Future<void> refresh() => _fetch(withSummary: true);

  /// Reconcile this retained page when the shell selects it again.
  void setShown(bool shown) {
    if (isClosed || shown == _isShown) return;
    _isShown = shown;
    if (!shown) return;
    if (state.status == AdminInventoryStatus.initial) {
      unawaited(load());
    } else {
      unawaited(refresh());
    }
  }

  void updateSearch(String value) {
    if (isClosed) return;
    final normalized = value.trim();
    if (normalized == state.search) return;
    emit(state.copyWith(search: normalized, page: 0));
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

  void setCategory(String? category) {
    if (isClosed) return;
    final normalized = category?.trim();
    final next = normalized == null || normalized.isEmpty ? null : normalized;
    if (next == state.category) return;
    emit(state.copyWith(category: next, clearCategory: next == null, page: 0));
    _fetch(withSummary: false);
  }

  void setStatusFilter(InventoryStatusFilter filter) {
    if (isClosed) return;
    if (filter == state.statusFilter) return;
    emit(state.copyWith(statusFilter: filter, page: 0));
    _fetch(withSummary: false);
  }

  void setBranch(String? branchId) {
    if (isClosed) return;
    if (branchId == state.branchId) return;
    emit(
      state.copyWith(
        branchId: branchId,
        clearBranch: branchId == null,
        page: 0,
      ),
    );
    _fetch(withSummary: true);
  }

  void setPage(int page) {
    if (isClosed) return;
    final maxPage = state.pages == 0 ? 0 : state.pages - 1;
    final target = page.clamp(0, maxPage);
    if (target == state.page) return;
    emit(state.copyWith(page: target));
    _fetch(withSummary: false);
  }

  void clearFilters() {
    if (isClosed) return;
    _searchTimer?.cancel();
    if (!state.hasActiveFilters) return;
    emit(
      state.copyWith(
        search: '',
        clearCategory: true,
        statusFilter: InventoryStatusFilter.all,
        clearBranch: true,
        page: 0,
      ),
    );
    _fetch(withSummary: true);
  }

  Future<List<AdminInventoryMaterialOption>> searchMaterials({
    String? search,
    String? branchId,
  }) {
    return _searchMaterials(search: search, branchId: branchId);
  }

  Future<InventoryCategoryMutationOutcome> createInventoryCategory(
    String name,
  ) => _mutateCategory(() => _repository.createInventoryCategory(name));

  Future<InventoryCategoryMutationOutcome> renameInventoryCategory({
    required String currentName,
    required String newName,
  }) => _mutateCategory(
    () => _repository.renameInventoryCategory(
      currentName: currentName,
      newName: newName,
    ),
  );

  Future<InventoryCategoryMutationOutcome> deleteInventoryCategory({
    required String name,
    String? reassignTo,
  }) => _mutateCategory(
    () =>
        _repository.deleteInventoryCategory(name: name, reassignTo: reassignTo),
  );

  final InventoryRepository _repository;

  Future<InventoryCategoryMutationOutcome> _mutateCategory(
    Future<InventoryCategoryMutationOutcome> Function() mutate,
  ) async {
    final outcome = await mutate();
    if (!isClosed && outcome == InventoryCategoryMutationOutcome.success) {
      await refresh();
    }
    return outcome;
  }

  Future<InventoryMaterialSaveOutcome> saveMaterial(
    AdminInventoryDraft draft,
  ) async {
    final outcome = await _saveMaterial(draft);
    if (!isClosed && outcome == InventoryMaterialSaveOutcome.saved) {
      await refresh();
    }
    return outcome;
  }

  Future<InventoryMutationOutcome> deleteMaterial(String materialId) async {
    final outcome = await _deleteMaterial(materialId);
    if (!isClosed && outcome == InventoryMutationOutcome.success) {
      await refresh();
    }
    return outcome;
  }

  Future<InventoryMovementOutcome> recordMovement(
    AdminStockMovementDraft draft,
  ) async {
    final outcome = await _recordMovement(draft);
    if (!isClosed && outcome == InventoryMovementOutcome.success) {
      await refresh();
    }
    return outcome;
  }

  Future<void> _fetch({required bool withSummary, bool first = false}) async {
    if (isClosed) return;
    // Every fetch already includes the latest search text.
    _searchTimer?.cancel();
    final request = ++_requestId;
    if (first) {
      emit(
        state.copyWith(
          status: AdminInventoryStatus.loading,
          clearError: true,
          isRefreshingRows: false,
        ),
      );
    } else {
      emit(state.copyWith(isRefreshingRows: true, clearError: true));
    }

    final rowsFuture = _loadInventoryPage(
      search: state.search,
      category: state.category,
      status: state.statusFilter.value,
      branchId: state.branchId,
      page: state.page,
      pageSize: state.pageSize,
    );
    final metricsFuture = withSummary
        ? _loadMetricsSafely()
        : Future<AdminInventoryMetrics?>.value(null);
    final filtersFuture = withSummary
        ? _loadFiltersSafely()
        : Future<AdminInventoryFilters?>.value(null);

    Object? pageFailure;
    var page = const AdminInventoryPage();
    try {
      page = await rowsFuture;
    } catch (error) {
      pageFailure = error;
    }
    final metrics = await metricsFuture;
    final filters = await filtersFuture;
    if (isClosed || request != _requestId) return;

    if (pageFailure != null) {
      emit(
        state.copyWith(
          status: state.hasItems
              ? AdminInventoryStatus.ready
              : AdminInventoryStatus.failure,
          metrics: metrics,
          hasMetrics: state.hasMetrics || metrics != null,
          filters: filters,
          isRefreshingRows: false,
          errorMessage: adminErrorMessage(pageFailure),
        ),
      );
      return;
    }

    final summaryFailure = withSummary && (metrics == null || filters == null);

    // A filter change can remove the last row of the current page; step back
    // to the last page that still has data instead of showing an empty page.
    final pages = page.total <= 0
        ? 0
        : (page.total + state.pageSize - 1) ~/ state.pageSize;
    if (page.rows.isEmpty && page.total > 0 && state.page >= pages) {
      emit(state.copyWith(page: pages - 1));
      return _fetch(withSummary: false);
    }

    emit(
      state.copyWith(
        status: AdminInventoryStatus.ready,
        items: page.rows,
        total: page.total,
        metrics: metrics,
        hasMetrics: state.hasMetrics || metrics != null,
        filters: filters,
        isRefreshingRows: false,
        errorMessage: summaryFailure ? S.inventorySummaryRefreshFailed : null,
        clearError: !summaryFailure,
      ),
    );
  }

  Future<AdminInventoryMetrics?> _loadMetricsSafely() async {
    try {
      return await _loadInventoryMetrics(branchId: state.branchId);
    } catch (_) {
      return null;
    }
  }

  Future<AdminInventoryFilters?> _loadFiltersSafely() async {
    try {
      return await _loadInventoryFilters();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> close() {
    _searchTimer?.cancel();
    return super.close();
  }
}
