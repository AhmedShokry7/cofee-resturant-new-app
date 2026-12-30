import 'package:new_coffee/core/navigation/customer_page_route.dart';
import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/checkout_page.dart';
import 'package:new_coffee/features/menu/data/repositories/supabase_product_repository.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';
import 'package:new_coffee/features/product_subscriptions/data/repositories/product_subscription_repository.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/manager/product_subscriptions_cubit.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/manager/product_subscriptions_state.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/views/product_subscription_form_page.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/views/product_subscription_estimate_card.dart';
import 'package:new_coffee/shared/widgets/auth_guard.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';
import 'package:new_coffee/shared/utils/formatters.dart';

import 'product_subscription_summary_card.dart';

class MyProductSubscriptionsPage extends StatelessWidget {
  const MyProductSubscriptionsPage({
    super.key,
    this.subscriptionId,
    this.repository,
  });
  final String? subscriptionId;
  final ProductSubscriptionRepository? repository;
  static const routeName = '/my-product-subscriptions';

  @override
  Widget build(BuildContext context) {
    return AuthGuard(
      child: BlocProvider(
        create: (_) => ProductSubscriptionsCubit(
          repository ?? ProductSubscriptionRepository(),
        )..load(),
        child: _ProductSubscriptionsView(subscriptionId: subscriptionId),
      ),
    );
  }
}

class _ProductSubscriptionsView extends StatelessWidget {
  const _ProductSubscriptionsView({this.subscriptionId});
  final String? subscriptionId;

  Future<void> _openForm(BuildContext context) async {
    await Navigator.of(context)
        .pushNamed(ProductSubscriptionFormPage.routeName);
    if (context.mounted) context.read<ProductSubscriptionsCubit>().load();
  }

  Future<void> _editSchedule(
    BuildContext context,
    ProductSubscription subscription,
  ) async {
    await Navigator.of(context).push(
      CustomerPageRoute<void>(
        builder: (_) => ProductSubscriptionFormPage(subscription: subscription),
      ),
    );
    if (context.mounted) context.read<ProductSubscriptionsCubit>().load();
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return S.activeStatus;
      case 'paused':
        return S.paused;
      case 'cancelled':
      case 'canceled':
        return S.cancelledStatus;
      default:
        return status;
    }
  }

  Widget _statusPill(BuildContext context, String status) {
    final active = status.toLowerCase() == 'active';
    final color = active ? AppColor.successColor : AppColor.greyColor;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        _statusLabel(status),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: active ? AppColor.successColorDeep : AppColor.greyColor,
          fontWeight: AppFontWeights.semiBold,
        ),
      ),
    );
  }

  String _dateTime(DateTime value) {
    final riyadh = value.toUtc().add(const Duration(hours: 3));
    final time =
        '${riyadh.hour.toString().padLeft(2, '0')}:${riyadh.minute.toString().padLeft(2, '0')}';
    return '${Formatters.date(riyadh)} · $time ${S.riyadhTimeZone}';
  }

  String _itemName(ProductSubscriptionItem item) => AppLocale.instance.isArabic
      ? (item.productNameAr ?? item.productNameEn ?? item.productId)
      : (item.productNameEn ?? item.productNameAr ?? item.productId);

  Future<void> _confirmCancel(BuildContext context, String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(S.cancelSubscription),
        actions: [
          CustomTextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(S.cancel),
          ),
          CustomTextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              S.confirm,
              style: AppFonts.base(ctx).copyWith(color: AppColor.errorColor),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      context.read<ProductSubscriptionsCubit>().cancel(id);
    }
  }

  Future<void> _skipRun(
    BuildContext context,
    ProductSubscriptionRun run,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.skipThisOccurrence),
        content: Text(S.skipSubscriptionOccurrenceConfirm),
        actions: [
          CustomTextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(S.cancel),
          ),
          CustomFilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(S.confirm),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      context.read<ProductSubscriptionsCubit>().skipRun(run.id);
    }
  }

  Future<void> _reviewDueRun(
    BuildContext context,
    ProductSubscription subscription,
    ProductSubscriptionRun run,
  ) async {
    final cart = context.read<CartCubit>();
    final checkout = context.read<CheckoutCubit>();
    final navigator = Navigator.of(context);
    if (cart.state.items.isNotEmpty) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          content: Text(S.replaceCartForSubscription),
          actions: [
            CustomTextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(S.cancel),
            ),
            CustomFilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(S.confirm),
            ),
          ],
        ),
      );
      if (replace != true || !context.mounted) return;
    }

    try {
      final products = await SupabaseProductRepository().getByIds(
        subscription.items.map((item) => item.productId).toList(),
        branchId: subscription.branchId,
      );
      final productsById = {
        for (final product in products) product.id: product,
      };
      if (subscription.items.any(
        (item) => !productsById.containsKey(item.productId),
      )) {
        throw StateError('A scheduled product is no longer available.');
      }
      await checkout.prepareSubscriptionOrder(
        runId: run.id,
        targetBranchId: subscription.branchId,
        fulfillmentType: subscription.fulfillmentType,
        addressId: subscription.deliveryAddressId,
      );
      if (!context.mounted) return;
      await cart.setBranch(subscription.branchId);
      cart.clear();
      for (final item in subscription.items) {
        cart.add(
          productsById[item.productId]!,
          quantity: item.quantity,
          note: item.note ?? '',
          optionValueIds: item.optionValueIds,
        );
      }
      await navigator.pushNamed(CheckoutPage.routeName);
      if (context.mounted) context.read<ProductSubscriptionsCubit>().load();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(content: Text(S.couldNotPrepareSubscriptionOrder)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: DesignText(
          S.productSubscriptions,
          page: 'my_product_subscriptions',
          label: 'title',
        ),
      ),
      body: BlocConsumer<ProductSubscriptionsCubit, ProductSubscriptionsState>(
        listenWhen: (previous, current) =>
            previous.error != current.error &&
            current.error == ProductSubscriptionsError.action,
        listener: (context, state) {
          if (state.error == ProductSubscriptionsError.action) {
            ScaffoldMessenger.of(context)
              ..dismissAppToasts()
              ..showAppToast(
                SnackBar(content: Text(S.productSubscriptionUpdateFailed)),
              );
          }
        },
        builder: (context, state) {
          if (state.status == ProductSubscriptionsStatus.loading &&
              state.items.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.error == ProductSubscriptionsError.load &&
              state.items.isEmpty) {
            return EmptyState(
              icon: AppIcons.repeat,
              title: S.couldNotLoadProductSubscriptions,
              subtitle: S.tryAgainLater,
              actionLabel: S.retry,
              onAction: () => context.read<ProductSubscriptionsCubit>().load(),
            );
          }
          final items = state.items
              .where(
                (item) =>
                    (subscriptionId != null ||
                        !{
                          'cancelled',
                          'canceled',
                        }.contains(item.status.trim().toLowerCase())) &&
                    (subscriptionId == null || item.id == subscriptionId),
              )
              .toList();
          if (items.isEmpty) {
            return EmptyState(
              icon: AppIcons.repeat,
              title: S.noProductSubscriptionsYet,
              subtitle: S.productSubscriptionsHint,
              actionLabel: S.newProductSubscription,
              onAction: () => _openForm(context),
            );
          }
          return Column(
            children: [
              if (state.status == ProductSubscriptionsStatus.loading)
                const LinearProgressIndicator(),
              if (state.error == ProductSubscriptionsError.load)
                MaterialBanner(
                  leading: const Icon(Icons.cloud_off_outlined),
                  content: Text(S.couldNotLoadProductSubscriptions),
                  actions: [
                    CustomTextButton(
                      onPressed: () =>
                          context.read<ProductSubscriptionsCubit>().load(),
                      child: Text(S.retry),
                    ),
                  ],
                ),
              Expanded(
                child: RefreshIndicator(
                  key: const ValueKey('product-subscriptions-refresh'),
                  onRefresh: () =>
                      context.read<ProductSubscriptionsCubit>().load(),
                  child: ListView.separated(
                    padding: AppLayout.pageBody,
                    itemCount: items.length + (subscriptionId == null ? 1 : 0),
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      if (subscriptionId == null && index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Text(
                            S.productSubscriptionsShortIntro,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        );
                      }
                      final subscription =
                          items[index - (subscriptionId == null ? 1 : 0)];
                      if (subscriptionId == null) {
                        return ProductSubscriptionSummaryCard(
                          subscription: subscription,
                          onOpen: () async {
                            await Navigator.of(context).push(
                              CustomerPageRoute<void>(
                                builder: (_) => BlocProvider.value(
                                  value: context
                                      .read<ProductSubscriptionsCubit>(),
                                  child: _ProductSubscriptionsView(
                                    subscriptionId: subscription.id,
                                  ),
                                ),
                              ),
                            );
                            if (context.mounted) {
                              context.read<ProductSubscriptionsCubit>().load();
                            }
                          },
                        );
                      }
                      final isActive =
                          subscription.status.toLowerCase() == 'active';
                      final isPaused =
                          subscription.status.toLowerCase() == 'paused';
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      subscription.name?.trim().isNotEmpty ==
                                              true
                                          ? subscription.name!
                                          : S.productSubscriptions,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                  _statusPill(context, subscription.status),
                                  PopupMenuButton<String>(
                                    onSelected: (value) {
                                      if (value == 'edit') {
                                        _editSchedule(context, subscription);
                                      } else if (value == 'pause') {
                                        context
                                            .read<ProductSubscriptionsCubit>()
                                            .pause(subscription.id);
                                      } else if (value == 'resume') {
                                        context
                                            .read<ProductSubscriptionsCubit>()
                                            .resume(subscription.id);
                                      } else if (value == 'cancel') {
                                        _confirmCancel(
                                          context,
                                          subscription.id,
                                        );
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      if ((isActive || isPaused) &&
                                          subscription.pendingRuns.isEmpty)
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text(S.editRecurringSchedule),
                                        ),
                                      if (isActive)
                                        PopupMenuItem(
                                          value: 'pause',
                                          child: Text(S.pause),
                                        ),
                                      if (isPaused)
                                        PopupMenuItem(
                                          value: 'resume',
                                          child: Text(S.resume),
                                        ),
                                      if (isActive || isPaused)
                                        PopupMenuItem(
                                          value: 'cancel',
                                          child: Text(
                                            S.cancel,
                                            style: AppFonts.base(context)
                                                .copyWith(
                                                  color: AppColor.errorColor,
                                                ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                S.repeatInterval(
                                  subscription.intervalValue,
                                  subscription.frequency,
                                ),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              if (subscription.branchNameAr != null ||
                                  subscription.branchNameEn != null)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.xs,
                                  ),
                                  child: Text(
                                    '${S.branch}: ${AppLocale.instance.isArabic ? subscription.branchNameAr ?? subscription.branchNameEn : subscription.branchNameEn ?? subscription.branchNameAr}',
                                  ),
                                ),
                              if (subscription.pendingRuns.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.xs,
                                  ),
                                  child: Text(
                                    S.productSubscriptionReadyLabel,
                                    style: AppFonts.base(context).copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      fontWeight: AppFontWeights.semiBold,
                                    ),
                                  ),
                                )
                              else if (subscription.nextRunAt != null)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.xs,
                                  ),
                                  child: Text(
                                    '${S.nextRun}: ${_dateTime(subscription.nextRunAt!)}',
                                  ),
                                ),
                              Text(
                                _fulfillmentLabel(subscription.fulfillmentType),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              ProductSubscriptionEstimateCard(
                                subscription: subscription,
                              ),
                              if (subscription.items.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  S.product,
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                for (final item in subscription.items)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.local_cafe_outlined,
                                    ),
                                    title: Text(_itemName(item)),
                                    trailing: Text('× ${item.quantity}'),
                                  ),
                              ],
                              if (subscription.runs.any(
                                (run) => run.status != 'pending',
                              )) ...[
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  S.recurringHistory,
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                for (final run in subscription.runs.where(
                                  (item) => item.status != 'pending',
                                ))
                                  ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      run.status == 'completed'
                                          ? AppIcons.checkmark
                                          : AppIcons.calendar,
                                    ),
                                    title: Text(
                                      run.status == 'completed'
                                          ? S.recurringConfirmed
                                          : run.status == 'skipped'
                                          ? S.recurringSkipped
                                          : run.status,
                                    ),
                                    subtitle: Text(_dateTime(run.scheduledFor)),
                                  ),
                              ],
                              if (isActive &&
                                  subscription.pendingRuns.isEmpty) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Text(S.productSubscriptionWaitingShort),
                              ],
                              if (isPaused) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Text(S.productSubscriptionPausedHelp),
                                CustomFilledButton(
                                  onPressed: () => context
                                      .read<ProductSubscriptionsCubit>()
                                      .resume(subscription.id),
                                  child: Text(S.resume),
                                ),
                              ],
                              for (final run in subscription.pendingRuns) ...[
                                const SizedBox(height: AppSpacing.md),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  decoration: BoxDecoration(
                                    color: AppColor.lightGreyColor,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.r12,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        S.productSubscriptionOrderDue,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge,
                                      ),
                                      const SizedBox(height: AppSpacing.xxs),
                                      Text(_dateTime(run.scheduledFor)),
                                      const SizedBox(height: AppSpacing.sm),
                                      CustomFilledButton.icon(
                                        onPressed: isActive
                                            ? () => _reviewDueRun(
                                                context,
                                                subscription,
                                                run,
                                              )
                                            : null,
                                        icon: const Icon(AppIcons.bag),
                                        label: Text(S.reviewAndConfirmOrder),
                                      ),
                                      Align(
                                        alignment:
                                            AlignmentDirectional.centerEnd,
                                        child: CustomTextButton(
                                          onPressed: () =>
                                              _skipRun(context, run),
                                          child: Text(S.skipThisOccurrence),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: subscriptionId != null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openForm(context),
              icon: const Icon(AppIcons.add),
              label: Text(S.newProductSubscription),
            ),
    );
  }

  String _fulfillmentLabel(String type) =>
      type == 'delivery' ? S.delivery : S.pickup;
}
