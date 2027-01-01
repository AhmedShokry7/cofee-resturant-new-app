import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/payment/presentation/views/card_payment_page.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/manager/subscription/subscription_cubit.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plan_details_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_renewal_choice.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_invoice_buyer_dialog.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/widgets/subscription_plan_card.dart';
import 'package:new_coffee/shared/widgets/auth_guard.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

class SubscriptionPlansPage extends StatelessWidget {
  const SubscriptionPlansPage({super.key});

  static const routeName = '/subscriptions';

  /// The tall cell shape the plan card is measured against in its tests:
  /// a full-bleed picture with its caption at the foot needs a portrait
  /// cell, so the ratio belongs beside the card that uses it.
  static const SliverGridDelegate gridDelegate =
      SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpacing.md,
        mainAxisSpacing: AppSpacing.md,
        // A slightly taller cell keeps the price/cup facts readable at the
        // compact phone grid width without clipping their labels.
        childAspectRatio: 0.58,
      );

  @override
  Widget build(BuildContext context) {
    // The plans read only through `subscriptions.list_plans`, which the server
    // grants to `authenticated` (083). A guest would get a permission error and
    // a retry that can never work, so the shared prompt comes first and no
    // request is made at all.
    return AuthGuard(
      child: BlocProvider(
        create: (context) => SubscriptionCubit(
          repository: context.read<SubscriptionRepository>(),
          branchId: context.read<BranchCubit>().state.selected?.id,
        )..load(),
        // Plans are sold per branch (083 filters on `p_branch_id`), and the
        // selector is on the shell under this page: choosing another branch
        // while the plans are open has to re-ask, or the customer is shown
        // prices for a branch they no longer stand at.
        child: BlocListener<BranchCubit, BranchState>(
          listenWhen: (previous, current) =>
              previous.selected?.id != current.selected?.id,
          listener: (context, state) =>
              context.read<SubscriptionCubit>().setBranch(state.selected?.id),
          child: const _SubscriptionPlansView(),
        ),
      ),
    );
  }
}

class _SubscriptionPlansView extends StatefulWidget {
  const _SubscriptionPlansView();

  @override
  State<_SubscriptionPlansView> createState() => _SubscriptionPlansViewState();
}

class _SubscriptionPlansViewState extends State<_SubscriptionPlansView> {
  bool _purchaseFlowActive = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: DesignText(
          S.subscriptionPlans,
          page: 'subscription_plans',
          label: 'subscriptionPlans',
        ),
      ),
      body: BlocBuilder<SubscriptionCubit, SubscriptionState>(
        builder: (context, state) {
          if (state.loading && state.plans.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.loadError != null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(S.couldNotLoadPlans, textAlign: TextAlign.center),
                  SizedBox(height: AppSpacing.md),
                  CustomFilledButton(
                    onPressed: () => context.read<SubscriptionCubit>().load(),
                    child: DesignText(
                      S.retry,
                      page: 'subscription_plans',
                      label: 'retry',
                    ),
                  ),
                ],
              ),
            );
          }
          if (state.plans.isEmpty) {
            return Center(
              child: DesignText(
                S.noPlansAvailable,
                page: 'subscription_plans',
                label: 'noPlansAvailable',
              ),
            );
          }
          return ListView.separated(
            padding: EdgeInsets.all(AppSpacing.lg),
            itemCount: state.plans.length,
            separatorBuilder: (context, index) =>
                const SizedBox(height: AppSpacing.lg),
            itemBuilder: (context, index) {
              final plan = state.plans[index];
              return SizedBox(
                height: AppSizes.px200,
                child: SubscriptionPlanCard(
                  plan: plan,
                  onTap: () => Navigator.of(context).pushNamed(
                    SubscriptionPlanDetailsPage.routeName,
                    arguments: SubscriptionPlanDetailsArgs(
                      plan: plan,
                      branchId: context.read<BranchCubit>().state.selected?.id,
                    ),
                  ),
                  // A write in flight makes this cell's answer unknown: a
                  // second tap could open a payment for a subscription the
                  // first one is still creating.
                  busy: state.isMutating || _purchaseFlowActive,
                  onSubscribe: () => _subscribe(context, plan),
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Starts the plan and pays for it, in that order.
  ///
  /// The subscription the payment is opened for is the one this call created.
  /// Reading it back out of the cubit's state could pick up a subscription the
  /// customer already had, which would charge the new plan's price to the old
  /// subscription's id.
  Future<void> _subscribe(BuildContext context, SubscriptionPlan plan) async {
    final cubit = context.read<SubscriptionCubit>();
    final messenger = ScaffoldMessenger.of(context);
    if (_purchaseFlowActive || cubit.state.isMutating) return;
    setState(() => _purchaseFlowActive = true);
    try {
      final autoRenew = await chooseSubscriptionRenewal(context, plan);
      if (autoRenew == null || !context.mounted) return;
      final buyerChoice = await chooseSubscriptionInvoiceBuyer(context);
      if (buyerChoice == null || !context.mounted) return;
      final subscription = await cubit.subscribe(plan, autoRenew: autoRenew);
      if (subscription == null) {
        messenger.showAppToast(
          SnackBar(
            content: DesignText(
              S.couldNotStartSubscription,
              page: 'subscription_plans',
              label: 'couldNotStartSubscription',
            ),
          ),
        );
        return;
      }
      if (!context.mounted) return;
      final repository = context.read<SubscriptionRepository>();
      await repository.setInvoiceBuyer(
        subscriptionId: subscription.id,
        buyer: buyerChoice['kind'] == 'business' ? buyerChoice : null,
      );
      final quote = await repository.paymentQuote(
        subscriptionId: subscription.id,
      );
      if (quote['ready'] != true || quote['environment'] != 'production') {
        messenger.showAppToast(
          SnackBar(content: Text(S.subscriptionInvoiceConfigurationPending)),
        );
        return;
      }
      final amount = double.tryParse('${quote['amount']}');
      final currency = '${quote['currency_code'] ?? ''}';
      if (amount == null || amount <= 0 || currency.isEmpty) {
        throw StateError('Subscription payment quote is invalid.');
      }
      if (!context.mounted) return;
      CardPaymentPage.pushForSubscription(
        context,
        subscriptionId: subscription.id,
        amount: amount,
        currency: currency,
      );
    } catch (_) {
      if (!context.mounted) return;
      messenger.showAppToast(
        SnackBar(content: Text(S.subscriptionInvoiceConfigurationPending)),
      );
    } finally {
      if (mounted) setState(() => _purchaseFlowActive = false);
    }
  }
}
