import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/payment/presentation/views/card_payment_page.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/manager/subscription/subscription_cubit.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/widgets/subscription_detail_row.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/widgets/subscription_plan_image.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_renewal_choice.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_invoice_buyer_dialog.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

class SubscriptionPlanDetailsArgs {
  const SubscriptionPlanDetailsArgs({
    required this.plan,
    required this.branchId,
  });
  final SubscriptionPlan plan;
  final String? branchId;
}

class SubscriptionPlanDetailsPage extends StatelessWidget {
  const SubscriptionPlanDetailsPage({
    super.key,
    required this.plan,
    this.branchId,
  });

  final SubscriptionPlan plan;
  final String? branchId;

  static const routeName = '/subscription-plan-details';

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = SubscriptionCubit(
          repository: context.read<SubscriptionRepository>(),
          branchId: branchId,
        );
        // A plan that covers every product has no list to read, so the page
        // asks only for the one it can show.
        if (plan.coversSelectedProducts) cubit.loadPlanProducts(plan.id);
        return cubit;
      },
      child: _PlanDetailsView(plan: plan),
    );
  }
}

class _PlanDetailsView extends StatefulWidget {
  const _PlanDetailsView({required this.plan});

  final SubscriptionPlan plan;

  @override
  State<_PlanDetailsView> createState() => _PlanDetailsViewState();
}

class _PlanDetailsViewState extends State<_PlanDetailsView> {
  bool _purchaseFlowActive = false;

  SubscriptionPlan get plan => widget.plan;

  /// Starts the plan and pays for it, in that order.
  ///
  /// The subscription the payment is opened for is the row this call created.
  /// Reading it back out of the cubit's state could pick up a subscription the
  /// customer already had, which would charge this plan's price to that other
  /// subscription's id.
  Future<void> _subscribe(BuildContext context) async {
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
          SnackBar(content: Text(S.couldNotStartSubscription)),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(plan.name.isEmpty ? S.planDetails : plan.name),
      ),
      body: BlocBuilder<SubscriptionCubit, SubscriptionState>(
        builder: (context, state) {
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              if (plan.imageUrl != null && plan.imageUrl!.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.md),
                  child: SubscriptionPlanImage(imageUrl: plan.imageUrl!),
                ),
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(plan.name, style: AppFonts.semiBold20(context)),
                    if (plan.description.isNotEmpty) ...[
                      SizedBox(height: AppSpacing.sm),
                      Text(
                        plan.description,
                        style: AppFonts.regular14(context)
                            .copyWith(color: AppColor.textSecondary),
                      ),
                    ],
                    SizedBox(height: AppSpacing.md),
                    Container(
                      padding: EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColor.primarySoft,
                        borderRadius: BorderRadius.circular(AppRadius.r16),
                        border: Border.all(color: AppColor.primaryColor),
                      ),
                      child: SubscriptionDetailRow(
                        label: S.priceLabel,
                        value: Formatters.price(plan.price, plan.currencyCode),
                        style: AppFonts.semiBold20(context)
                            .copyWith(color: AppColor.primaryColor),
                      ),
                    ),
                    SizedBox(height: AppSpacing.md),
                    _PlanFacts(plan: plan),
                    if (plan.coversSelectedProducts) ...[
                      SizedBox(height: AppSpacing.md),
                      Text(
                        S.includedProducts,
                        style: AppFonts.semiBold16(context),
                      ),
                      SizedBox(height: AppSpacing.xs),
                      _IncludedProducts(
                        state: state,
                        currencyCode: plan.currencyCode,
                        onRetry: () => context
                            .read<SubscriptionCubit>()
                            .loadPlanProducts(plan.id),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: BlocBuilder<SubscriptionCubit, SubscriptionState>(
        builder: (context, state) {
          return Container(
            decoration: BoxDecoration(
              color: AppColor.cardSurface,
              border: Border(top: BorderSide(color: AppColor.borderColor)),
            ),
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    Text(
                      Formatters.price(plan.price, plan.currencyCode),
                      style: AppFonts.bold20(context)
                          .copyWith(color: AppColor.primaryColor),
                    ),
                    SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: CustomFilledButton(
                        // A second tap cannot tell whether the first created a
                        // subscription, and paying twice is the worse answer.
                        onPressed: state.isMutating || _purchaseFlowActive
                            ? null
                            : () => _subscribe(context),
                        child: Text(S.subscribeNow),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Paired fact cards use an intrinsic row height so both cards stay aligned,
/// including when translated labels wrap onto an extra line.
class _PlanFacts extends StatelessWidget {
  const _PlanFacts({required this.plan});

  final SubscriptionPlan plan;

  @override
  Widget build(BuildContext context) {
    final facts = <(String, String)>[
      (S.durationLabel, plan.durationLabel),
      (S.cupsPerCycle, S.cupsCount(plan.cupsPerCycle)),
      (S.rolloverCap, S.cupsCount(plan.rolloverCapCups)),
      if (plan.offersBonus) (S.extraCredit, Formatters.amount(plan.bonusValue)),
      (S.renewalLabel, plan.renewalPolicyLabel),
      (S.branchLabel, plan.allBranches ? S.allBranches : S.selectedBranches),
      (S.productsLabel, plan.productScopeLabel),
    ];

    return Column(
      children: [
        for (var index = 0; index < facts.length; index += 2) ...[
          if (index > 0) SizedBox(height: AppSpacing.sm),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _factCard(facts[index])),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: index + 1 < facts.length
                      ? _factCard(facts[index + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _factCard((String, String) fact) => Container(
    constraints: const BoxConstraints(minHeight: 58),
    padding: EdgeInsets.all(AppSpacing.md),
    alignment: AlignmentDirectional.centerStart,
    decoration: BoxDecoration(
      color: AppColor.cardSurface,
      borderRadius: BorderRadius.circular(AppRadius.r16),
      border: Border.all(color: AppColor.borderColor),
    ),
    child: SubscriptionDetailRow(label: fact.$1, value: fact.$2),
  );
}

/// The products a "selected products" plan covers.
///
/// A read that has not come back yet and one that found nothing are shown
/// apart, so an empty list never looks like a spinner that never stops.
class _IncludedProducts extends StatelessWidget {
  const _IncludedProducts({
    required this.state,
    required this.currencyCode,
    required this.onRetry,
  });

  final SubscriptionState state;
  final String currencyCode;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (state.planProductsError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(S.couldNotLoadPlanProducts, style: AppFonts.regular14(context)),
          CustomTextButton(onPressed: onRetry, child: Text(S.retry)),
        ],
      );
    }
    final products = state.planProducts;
    if (products == null) {
      return Padding(
        padding: EdgeInsets.all(AppSpacing.sm),
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    if (products.isEmpty) return Text(S.noProductsYet);
    return Column(
      children: [
        for (final product in products) ...[
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            color: AppColor.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.r16),
              side: BorderSide(color: AppColor.borderColor),
            ),
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.r12),
                    child: Container(
                      width: AppSizes.px48,
                      height: AppSizes.px48,
                      color: AppColor.surfaceColor,
                      child: DbImage(
                        image: product.imageUrl,
                        fit: BoxFit.cover,
                        width: AppSizes.px48,
                        height: AppSizes.px48,
                      ),
                    ),
                  ),
                  SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.name, style: AppFonts.semiBold14(context)),
                        SizedBox(height: AppSpacing.xxs),
                        Text(
                          Formatters.price(product.price, currencyCode),
                          style: AppFonts.regular14(context)
                              .copyWith(color: AppColor.primaryColor),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColor.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${S.allowedConsumption}: ${product.quantity}',
                      style: AppFonts.semiBold12(context)
                          .copyWith(color: AppColor.primaryColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}
