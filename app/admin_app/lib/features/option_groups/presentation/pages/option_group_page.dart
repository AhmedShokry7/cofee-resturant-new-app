import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/catalog/data/services/catalog_realtime_feed.dart';
import 'package:admin_app/features/option_groups/presentation/manager/admin_option_group_cubit.dart';
import 'package:admin_app/features/option_groups/presentation/manager/admin_option_group_state.dart';
import 'package:admin_app/features/option_groups/presentation/widgets/option_group_data_dialog.dart';
import 'package:admin_app/features/option_groups/presentation/widgets/option_group_page_actions.dart';
import 'package:admin_app/features/option_groups/presentation/widgets/option_group_page_body.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

/// شاشة الأحجام والإضافات: يقرؤها كل موظف يفتح اللوحة، أما كتابتها فتطلب
/// `catalog.product.write` (020)، فتُفتح الصفحة للقراءة وأدوات الكتابة تُحجب
/// عمن ترفض قاعدته الكتابة.
class OptionGroupPage extends StatefulWidget {
  const OptionGroupPage({
    super.key,
    required this.searchController,
    this.cubit,
    this.liveFeed,
    this.canManage = false,
    this.isShown = true,
  });

  static const String routeName = '/option-groups';

  final AdminSearchController searchController;
  final AdminOptionGroupCubit? cubit;
  final PostgresChangesFeed? liveFeed;
  final bool canManage;
  final bool isShown;

  @override
  State<OptionGroupPage> createState() => _OptionGroupPageState();
}

class _OptionGroupPageState extends State<OptionGroupPage>
    with WidgetsBindingObserver {
  late final AdminOptionGroupCubit _cubit;
  late final bool _ownsCubit;
  late final PostgresChangesFeed? _liveFeed;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminOptionGroupCubit();
    _liveFeed =
        widget.liveFeed ??
        (SupabaseService.isReady ? OptionGroupRealtimeFeed() : null);
    WidgetsBinding.instance.addObserver(this);
    if (widget.isShown) {
      if (_ownsCubit) _refreshSafely();
      _startLiveUpdates();
    }
    widget.searchController.bind(_onSearch);
  }

  /// The shell keeps this page alive: when it is shown again it
  /// receives a fresh widget, so it rebinds the search of the shell
  /// here instead of on a remount that would refetch everything.
  @override
  void didUpdateWidget(OptionGroupPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
    if (widget.isShown != oldWidget.isShown) {
      if (widget.isShown) {
        if (_ownsCubit) _refreshSafely();
        _startLiveUpdates();
      } else {
        _stopLiveUpdates();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_ownsCubit && widget.isShown && state == AppLifecycleState.resumed) {
      _refreshSafely();
    }
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    WidgetsBinding.instance.removeObserver(this);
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
    if (!mounted || !widget.isShown) return;
    try {
      await _cubit.load();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'admin option group live refresh',
        ),
      );
    }
  }

  void _onSearch(String query) {
    setState(() => _searchQuery = query.trim());
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminOptionGroupCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminOptionGroupCubit, AdminOptionGroupState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasGroups) {
            return const AdminLoadingView();
          }
          if (state.status == AdminOptionGroupStatus.failure &&
              !state.hasGroups) {
            return AdminFailureView(
              message: state.errorMessage,
              onRetry: _cubit.load,
            );
          }
          return OptionGroupPageBody(
            groups: state.groups,
            search: _searchQuery,
            onAdd: widget.canManage
                ? () => showOptionGroupCreateDialog(
                    context: context,
                    cubit: _cubit,
                    products: state.products,
                    categories: state.categories,
                  )
                : null,
            onEdit: widget.canManage
                ? (group) => showOptionGroupEditDialog(
                    context: context,
                    cubit: _cubit,
                    group: group,
                    products: state.products,
                    categories: state.categories,
                  )
                : null,
            onDelete: widget.canManage
                ? (group) => confirmDeleteOptionGroup(context, _cubit, group)
                : null,
            onToggleActive: widget.canManage
                ? (group) => toggleOptionGroupActive(context, _cubit, group)
                : null,
          );
        },
      ),
    );
  }
}
