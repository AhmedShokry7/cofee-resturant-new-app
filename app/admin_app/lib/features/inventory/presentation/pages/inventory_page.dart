import 'dart:async';

import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_item.dart';
import 'package:admin_app/features/inventory/domain/entities/inventory_mutation_outcome.dart';
import 'package:admin_app/features/inventory/presentation/manager/admin_inventory_cubit.dart';
import 'package:admin_app/features/inventory/presentation/manager/admin_inventory_state.dart';
import 'package:admin_app/features/inventory/presentation/widgets/inventory_format.dart';
import 'package:admin_app/features/inventory/presentation/widgets/inventory_material_dialog.dart';
import 'package:admin_app/features/inventory/presentation/widgets/inventory_movement_dialog.dart';
import 'package:admin_app/features/inventory/presentation/widgets/inventory_categories_dialog.dart';
import 'package:admin_app/features/inventory/presentation/widgets/inventory_page_body.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/shared/widgets/admin_feedback.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/features/inventory/data/services/inventory_realtime_feed.dart';

class InventoryPage extends StatefulWidget {
  const InventoryPage({
    super.key,
    required this.searchController,
    this.cubit,
    this.liveFeed,
    this.canAdjust = false,
    this.canEdit = false,
    this.isShown = true,
  });

  static const String routeName = '/inventory';

  final AdminSearchController searchController;
  final AdminInventoryCubit? cubit;
  final PostgresChangesFeed? liveFeed;

  /// Records movements against the stock of the branches in scope.
  final bool canAdjust;

  /// Creates, edits and deletes the material master.
  final bool canEdit;
  final bool isShown;

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage>
    with WidgetsBindingObserver {
  late final AdminInventoryCubit _cubit;
  late final bool _ownsCubit;
  late final PostgresChangesFeed? _liveFeed;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminInventoryCubit();
    _liveFeed =
        widget.liveFeed ??
        (SupabaseService.isReady ? InventoryRealtimeFeed() : null);
    WidgetsBinding.instance.addObserver(this);
    if (_ownsCubit) {
      if (widget.isShown) {
        _cubit.load();
      } else {
        _cubit.setShown(false);
      }
    }
    if (widget.isShown) _startLiveUpdates();
    widget.searchController.bind(_onSearch);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.isShown && state == AppLifecycleState.resumed) {
      _refreshSafely();
    }
  }

  /// The shell keeps this page alive: when it is shown again it
  /// receives a fresh widget, so it rebinds the search of the shell
  /// here instead of on a remount that would refetch everything.
  @override
  void didUpdateWidget(InventoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
    if (widget.isShown != oldWidget.isShown) {
      if (_ownsCubit) _cubit.setShown(widget.isShown);
      if (widget.isShown) {
        _startLiveUpdates();
      } else {
        _stopLiveUpdates();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.searchController.bind(null);
    _stopLiveUpdates();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _startLiveUpdates() => _liveFeed?.start(_refreshSafely);

  void _stopLiveUpdates() {
    final feed = _liveFeed;
    if (feed != null) unawaited(feed.dispose());
  }

  void _refreshSafely() => unawaited(_refreshSafelyAsync());

  Future<void> _refreshSafelyAsync() async {
    try {
      await _cubit.refresh();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'admin inventory live refresh',
        ),
      );
    }
  }

  void _onSearch(String query) => _cubit.updateSearch(query);

  void _onDirectorySearch(String value) {
    _cubit.updateSearch(value);
    widget.searchController.update(value);
  }

  void _clearFilters() {
    _cubit.clearFilters();
    widget.searchController.clear();
  }

  Future<void> _openMaterial([AdminInventoryItem? item]) async {
    if (!widget.canEdit) return;
    final saved = item == null
        ? await showInventoryMaterialCreateDialog(
            context: context,
            cubit: _cubit,
          )
        : await showInventoryMaterialEditDialog(
            context: context,
            cubit: _cubit,
            item: item,
          );
    if (saved != true || !mounted) return;
    _showMessage(item == null ? S.materialCreated : S.materialUpdated);
  }

  Future<void> _openCategories() async {
    if (!widget.canEdit) return;
    while (mounted) {
      final changed = await showInventoryCategoriesDialog(
        context: context,
        categories: _cubit.state.filters.categories,
        selectedCategory: _cubit.state.category,
        onSelected: _cubit.setCategory,
        onCreate: _cubit.createInventoryCategory,
        onRename: _cubit.renameInventoryCategory,
        onDelete: _cubit.deleteInventoryCategory,
      );
      if (changed != true || !mounted) return;
    }
  }

  Future<void> _openMovement([AdminInventoryItem? item]) async {
    if (!widget.canAdjust) return;
    final filters = _cubit.state.filters;
    if (!filters.hasBranches) {
      _showMessage(S.movementNoBranches, error: true);
      return;
    }
    final saved = await showInventoryMovementDialog(
      context: context,
      filters: filters,
      branchId: _cubit.state.branchId,
      initialItem: item,
      searchMaterials: _cubit.searchMaterials,
      onRecord: _cubit.recordMovement,
    );
    if (saved != true || !mounted) return;
    _showMessage(S.movementRecorded);
  }

  Future<void> _delete(AdminInventoryItem item) async {
    if (!widget.canEdit) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        title: Text(
          S.materialDeleteTitle,
          style: const TextStyle(
            fontSize: AppFontSizes.size15,
            fontWeight: AppFontWeights.bold,
          ),
        ),
        content: Text(
          S.materialDeleteMessage(inventoryMaterialName(item)),
          style: const TextStyle(
            fontSize: AppFontSizes.size11_5,
            height: AppTextHeights.line1_6,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColor.errorColor,
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            child: Text(
              S.delete,
              style: const TextStyle(
                fontSize: AppFontSizes.size11,
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    showUndoableDelete(
      context,
      deletedMessage: S.materialDeleted,
      onCommit: () async {
        final outcome = await _cubit.deleteMaterial(item.id);
        if (!mounted) return;
        if (outcome != InventoryMutationOutcome.success) {
          _showMessage(materialMutationErrorMessage(outcome), error: true);
        }
      },
    );
  }

  void _showMessage(String message, {bool error = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..dismissAppToasts()
      ..showAppToast(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppColor.errorColor : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminInventoryCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminInventoryCubit, AdminInventoryState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasData) {
            return const AdminLoadingView();
          }
          if (state.isFailure && !state.hasData) {
            return AdminFailureView(
              message: state.errorMessage,
              onRetry: _cubit.load,
            );
          }
          return InventoryPageBody(
            items: state.items,
            total: state.total,
            page: state.page,
            pages: state.pages,
            pageSize: state.pageSize,
            search: state.search,
            category: state.category,
            statusFilter: state.statusFilter,
            branchId: state.branchId,
            filters: state.filters,
            metrics: state.metrics,
            showMetrics: state.hasMetrics,
            isRefreshingRows: state.isRefreshingRows,
            canAdjust: widget.canAdjust,
            canEdit: widget.canEdit,
            onAdd: _openMaterial,
            onEdit: _openMaterial,
            onMovement: _openMovement,
            onRecordMovement: _openMovement,
            onDelete: _delete,
            onSearchChanged: _onDirectorySearch,
            onCategoryChanged: _cubit.setCategory,
            onStatusChanged: _cubit.setStatusFilter,
            onBranchChanged: _cubit.setBranch,
            onClearFilters: _clearFilters,
            onPageChanged: _cubit.setPage,
            onRefresh: _cubit.refresh,
            onManageCategories: _openCategories,
            onCategorySelection: _cubit.setCategory,
            selectedCategory: state.category,
            // القاعدة تُبقي الصفوف القديمة وتضبط الخطأ معًا كي لا تُحذف قائمة
            // صالحة لرفضٍ في إعادة القراءة؛ لذلك تُعرض الرسالة متى وُجدت، لا
            // حين تنقلب الحالة إلى failure وحدها.
            errorMessage: state.errorMessage,
          );
        },
      ),
    );
  }
}
