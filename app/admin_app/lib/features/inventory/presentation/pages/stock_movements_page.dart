import 'dart:async';

import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_stock_movement.dart';
import 'package:admin_app/features/inventory/presentation/manager/admin_stock_movements_cubit.dart';
import 'package:admin_app/features/inventory/presentation/manager/admin_stock_movements_state.dart';
import 'package:admin_app/features/inventory/presentation/widgets/inventory_movement_dialog.dart';
import 'package:admin_app/features/inventory/presentation/widgets/stock_movement_details_dialog.dart';
import 'package:admin_app/features/inventory/presentation/widgets/stock_movements_page_body.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/features/inventory/data/services/inventory_realtime_feed.dart';

class StockMovementsPage extends StatefulWidget {
  const StockMovementsPage({
    super.key,
    required this.searchController,
    this.cubit,
    this.liveFeed,
    this.canAdjust = false,
    this.isShown = true,
  });

  static const String routeName = '/stock-movements';

  final AdminSearchController searchController;
  final AdminStockMovementsCubit? cubit;
  final PostgresChangesFeed? liveFeed;

  /// Records movements against the stock of the branches in scope.
  final bool canAdjust;
  final bool isShown;

  @override
  State<StockMovementsPage> createState() => _StockMovementsPageState();
}

class _StockMovementsPageState extends State<StockMovementsPage>
    with WidgetsBindingObserver {
  late final AdminStockMovementsCubit _cubit;
  late final bool _ownsCubit;
  late final PostgresChangesFeed? _liveFeed;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminStockMovementsCubit();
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
  void didUpdateWidget(StockMovementsPage oldWidget) {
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
          library: 'admin stock movement live refresh',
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

  Future<void> _openMovement() async {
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
      searchMaterials: _cubit.searchMaterials,
      onRecord: _cubit.recordMovement,
    );
    if (saved != true || !mounted) return;
    _showMessage(S.movementRecorded);
  }

  Future<void> _openDetails(AdminStockMovement movement) {
    return showStockMovementDetailsDialog(context: context, movement: movement);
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
    return BlocProvider<AdminStockMovementsCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminStockMovementsCubit, AdminStockMovementsState>(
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
          return StockMovementsPageBody(
            movements: state.movements,
            total: state.total,
            page: state.page,
            pages: state.pages,
            pageSize: state.pageSize,
            search: state.search,
            type: state.type,
            period: state.period,
            branchId: state.branchId,
            filters: state.filters,
            metrics: state.metrics,
            showMetrics: state.hasMetrics,
            isRefreshingRows: state.isRefreshingRows,
            canAdjust: widget.canAdjust,
            onSearchChanged: _onDirectorySearch,
            onTypeChanged: _cubit.setType,
            onPeriodChanged: _cubit.setPeriod,
            onBranchChanged: _cubit.setBranch,
            onClearFilters: _clearFilters,
            onPageChanged: _cubit.setPage,
            onOpen: _openDetails,
            onRecordMovement: _openMovement,
            onRefresh: _cubit.refresh,
            // الحركات تُبقي سطورها السابقة عند رفض إعادة القراءة؛ الرسالة تُعرض
            // معها وإلا قرأ الموظف سجلًّا قديمًا كأنه حاضر.
            errorMessage: state.errorMessage,
          );
        },
      ),
    );
  }
}
