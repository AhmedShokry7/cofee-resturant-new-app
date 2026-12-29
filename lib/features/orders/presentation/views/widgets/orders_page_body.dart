import 'dart:async';

import 'package:new_coffee/shared/widgets/refresh_on_return.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/auth/presentation/views/auth_page.dart';
import 'package:new_coffee/features/orders/presentation/manager/orders/orders_cubit.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/presentation/views/orders_page.dart';
import 'package:new_coffee/features/orders/presentation/views/widgets/order_card.dart';
import 'package:new_coffee/features/orders/presentation/views/widgets/orders_tabs.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/shared/widgets/shimmer/page_skeletons.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class OrdersPageBody extends StatefulWidget {
  const OrdersPageBody({super.key});

  @override
  State<OrdersPageBody> createState() => _OrdersPageBodyState();
}

class _OrdersPageBodyState extends State<OrdersPageBody> {
  late final PageController _pages = PageController();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _selectStatus(OrderStatus status) {
    final index = OrderStatus.values.indexOf(status);
    if (_pages.hasClients && _pages.page?.round() != index) {
      unawaited(
        _pages.animateToPage(
          index,
          duration: MotionTokens.pageSlide,
          curve: MotionTokens.entranceCurve,
        ),
      );
    }
    unawaited(context.read<OrdersCubit>().selectStatus(status));
  }

  void _onPageChanged(int index) {
    unawaited(
      context.read<OrdersCubit>().selectStatus(OrderStatus.values[index]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        OrdersTabs(onSelected: _selectStatus),
        Expanded(
          child: RefreshOnReturn(
            onRefresh: () => context.read<OrdersCubit>().refresh(),
            child: PageView(
              controller: _pages,
              onPageChanged: _onPageChanged,
              children: [
                for (final status in OrderStatus.values)
                  _OrdersStatusPage(key: ValueKey(status), status: status),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OrdersStatusPage extends StatelessWidget {
  const _OrdersStatusPage({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) => BlocBuilder<OrdersCubit, OrdersState>(
    builder: (context, state) {
      if (state.status != status || (state.isLoading && state.orders.isEmpty)) {
        return const OrdersSkeleton();
      }
      if (state.signedOut) {
        return _SignInRequired(
          onSignIn: () => Navigator.of(context)
              .pushNamed(AuthPage.routeName, arguments: OrdersPage.routeName),
          onRetry: () => context.read<OrdersCubit>().refresh(),
        );
      }
      if (state.error != null && state.orders.isEmpty) {
        return _OrdersError(
          onRetry: () => context.read<OrdersCubit>().refresh(),
        );
      }
      final orders = state.grouped;
      if (orders.isEmpty) {
        return EmptyState(
          icon: AppIcons.package,
          title: S.noOrders,
          subtitle: S.ordersEmptyHint,
        );
      }
      return RefreshIndicator(
        onRefresh: () => context.read<OrdersCubit>().refresh(),
        child: ListView.builder(
          key: PageStorageKey<OrderStatus>(status),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppLayout.pageBody,
          itemCount: orders.length + (state.error == null ? 0 : 1),
          itemBuilder: (context, index) {
            if (state.error != null && index == 0) {
              return _StaleOrdersNotice(
                onRetry: () => context.read<OrdersCubit>().refresh(),
              );
            }
            final orderIndex = index - (state.error == null ? 0 : 1);
            return OrderCard(
              key: ValueKey(orders[orderIndex].orderId),
              order: orders[orderIndex],
            );
          },
        ),
      );
    },
  );
}

class _StaleOrdersNotice extends StatelessWidget {
  const _StaleOrdersNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: AppSpacing.md),
      padding: EdgeInsetsDirectional.only(
        start: AppSpacing.md,
        end: AppSpacing.sm,
        top: AppSpacing.sm,
        bottom: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColor.errorSurface,
        borderRadius: BorderRadius.circular(AppRadius.r12),
      ),
      child: Row(
        children: [
          Expanded(child: Text(S.couldNotLoadOrders)),
          CustomTextButton(onPressed: onRetry, child: Text(S.tryAgain)),
        ],
      ),
    ),
  );
}

class _SignInRequired extends StatelessWidget {
  const _SignInRequired({required this.onSignIn, required this.onRetry});

  final VoidCallback onSignIn;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // EmptyState already centres itself, so the buttons sit under its text
    // instead of inside a second frame around it.
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        EmptyState(
          icon: AppIcons.package,
          title: S.signInToSeeOrders,
          subtitle: S.orderHistoryAccount,
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: CustomBtn(text: S.signIn, onPressed: onSignIn),
        ),
        SizedBox(height: AppSpacing.sm),
        CustomTextButton(onPressed: onRetry, child: Text(S.retry)),
      ],
    );
  }
}

class _OrdersError extends StatelessWidget {
  const _OrdersError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // The state carries a sentence the customer can read; the provider's own
    // text stays in the log the cubit wrote it to.
    return EmptyState(
      icon: AppIcons.package,
      title: S.couldNotLoadOrders,
      actionLabel: S.tryAgain,
      onAction: onRetry,
    );
  }
}
