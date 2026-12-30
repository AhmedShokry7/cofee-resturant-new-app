import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/features/subscriptions_admin/domain/entities/admin_subscription.dart';
import 'package:admin_app/features/subscriptions_admin/domain/entities/admin_subscription_metrics.dart';
import 'package:admin_app/features/subscriptions_admin/presentation/manager/admin_subscription_cubit.dart';
import 'package:admin_app/features/subscriptions_admin/presentation/manager/admin_subscription_state.dart';
import 'package:admin_app/features/subscriptions_admin/presentation/widgets/create_subscription_dialog.dart';
import 'package:admin_app/features/subscriptions_admin/presentation/widgets/subscription_details_dialog.dart';
import 'package:admin_app/features/subscriptions_admin/presentation/widgets/subscription_page_body.dart';
import 'package:admin_app/features/recurring_product_orders_admin/presentation/pages/recurring_product_orders_page.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

class SubscriptionAdminPage extends StatefulWidget {
  const SubscriptionAdminPage({
    super.key,
    required this.searchController,
    this.cubit,
  });

  static const String routeName = '/subscriptionsAdmin';

  final AdminSearchController searchController;
  final AdminSubscriptionCubit? cubit;

  @override
  State<SubscriptionAdminPage> createState() => _SubscriptionAdminPageState();
}

class _SubscriptionAdminPageState extends State<SubscriptionAdminPage> {
  late final AdminSubscriptionCubit _cubit;
  late final bool _ownsCubit;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminSubscriptionCubit();
    if (_ownsCubit) _cubit.load();
    widget.searchController.bind(_onSearch);
  }

  /// The shell keeps this page alive: when it is shown again it
  /// receives a fresh widget, so it rebinds the search of the shell
  /// here instead of on a remount that would refetch everything.
  @override
  void didUpdateWidget(SubscriptionAdminPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _onSearch(String query) {
    setState(() => _searchQuery = query.trim());
  }

  Future<void> _createSubscription() =>
      showCreateSubscriptionDialog(context: context, cubit: _cubit);

  void _openSubscription(AdminSubscription subscription) {
    showSubscriptionDetailsDialog(
      context: context,
      subscription: subscription,
      cubit: _cubit,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              0,
            ),
            child: TabBar(
              tabs: [
                Tab(text: S.paidSubscriptionPackages),
                Tab(text: S.recurringProductOrders),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                BlocProvider<AdminSubscriptionCubit>.value(
                  value: _cubit,
                  child:
                      BlocBuilder<
                        AdminSubscriptionCubit,
                        AdminSubscriptionState
                      >(
                        builder: (context, state) {
                          if (state.isLoading && !state.hasSubscriptions) {
                            return const AdminLoadingView();
                          }
                          if (state.status == AdminSubscriptionStatus.failure &&
                              !state.hasSubscriptions) {
                            return AdminFailureView(
                              message: state.errorMessage,
                              onRetry: _cubit.load,
                            );
                          }
                          return SubscriptionPageBody(
                            subscriptions: state.subscriptions,
                            metrics: AdminSubscriptionMetrics.from(
                              state.subscriptions,
                            ),
                            search: _searchQuery,
                            onSearchChanged: widget.searchController.update,
                            onOpen: _openSubscription,
                            onCreate: _createSubscription,
                            errorMessage:
                                state.status == AdminSubscriptionStatus.failure
                                ? state.errorMessage
                                : null,
                            onRefresh: _cubit.load,
                          );
                        },
                      ),
                ),
                const RecurringProductOrdersPage(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
