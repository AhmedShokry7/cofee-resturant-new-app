import 'dart:async';

import 'package:new_coffee/core/navigation/customer_page_route.dart';
import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/payment/presentation/views/card_payment_page.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan_product.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_pickup_request.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_usage.dart';
import 'package:new_coffee/features/subscriptions/data/customer_subscription_realtime_feed.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/manager/subscription/subscription_cubit.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plans_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/widgets/subscription_detail_row.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/shared/widgets/auth_guard.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_preorder_repository.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_pickup_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_pickup_page.dart';
import 'package:qr/qr.dart';

class SubscriptionDetailsPage extends StatelessWidget {
  const SubscriptionDetailsPage({
    super.key,
    this.initialSubscriptionId,
    this.preorderRepository = const SubscriptionPreorderRepository(),
    this.pickupRepository,
  });

  final String? initialSubscriptionId;
  final SubscriptionPreorderRepository preorderRepository;
  final SubscriptionPickupRepository? pickupRepository;

  static const routeName = '/subscription-details';

  @override
  Widget build(BuildContext context) {
    // `my_subscription` is revoked from anon (074), so a guest cannot read a
    // subscription that does not exist yet. The shared prompt replaces the
    // request.
    return AuthGuard(
      child: BlocProvider(
        create: (context) {
          final cubit = SubscriptionCubit(
            repository: context.read<SubscriptionRepository>(),
            branchId: context.read<BranchCubit>().state.selected?.id,
            initialSubscriptionId: initialSubscriptionId,
          );
          cubit.load();
          return cubit;
        },
        // A renewal is priced by the plan the selected branch sells (083
        // filters on `p_branch_id`), so moving to another branch while this
        // page is open has to re-read it.
        child: BlocListener<BranchCubit, BranchState>(
          listenWhen: (previous, current) =>
              previous.selected?.id != current.selected?.id,
          listener: (context, state) =>
              context.read<SubscriptionCubit>().setBranch(state.selected?.id),
          child: _SubscriptionDetailsView(
            initiallyShowingDetails: initialSubscriptionId != null,
            preorderRepository: preorderRepository,
            pickupRepository: pickupRepository,
          ),
        ),
      ),
    );
  }
}

class _SubscriptionDetailsView extends StatefulWidget {
  const _SubscriptionDetailsView({
    required this.initiallyShowingDetails,
    required this.preorderRepository,
    this.pickupRepository,
  });

  final bool initiallyShowingDetails;

  // Kept for source compatibility with existing callers/tests. The preorder
  // entry point is no longer rendered (its RPCs are not deployed), so this
  // is intentionally not read here.
  // ignore: unused_field
  final SubscriptionPreorderRepository preorderRepository;
  final SubscriptionPickupRepository? pickupRepository;

  @override
  State<_SubscriptionDetailsView> createState() =>
      _SubscriptionDetailsViewState();
}

class _SubscriptionDetailsViewState extends State<_SubscriptionDetailsView>
    with WidgetsBindingObserver {
  late bool _showDetails = widget.initiallyShowingDetails;
  bool _openingPendingPayment = false;
  bool _openingPickup = false;
  int _pickupQrRefreshToken = 0;
  late final SubscriptionPickupRepository _pickupRepository =
      widget.pickupRepository ?? SubscriptionPickupRepository();
  CustomerSubscriptionRealtimeFeed? _subscriptionFeed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (SupabaseService.isReady && SupabaseService.isSignedIn) {
      final feed = CustomerSubscriptionRealtimeFeed(
        client: SupabaseService.client,
      );
      _subscriptionFeed = feed;
      feed.start(
        onChanged: _reloadSubscription,
        onIdentityChanged: _reloadSubscription,
      );
    }
  }

  void _reloadSubscription() {
    if (!mounted) return;
    unawaited(context.read<SubscriptionCubit>().load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reloadSubscription();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscriptionFeed?.dispose());
    _subscriptionFeed = null;
    super.dispose();
  }

  Future<void> _openPickup(SubscriptionCubit cubit) async {
    final subscription = cubit.state.subscription;
    if (_openingPickup ||
        cubit.state.loading ||
        cubit.state.loadError != null ||
        cubit.state.isMutating ||
        subscription == null ||
        !subscription.isActive) {
      return;
    }
    setState(() {
      _openingPickup = true;
    });
    try {
      final collected = await Navigator.of(context).push<bool>(
        CustomerPageRoute<bool>(
          builder: (_) => SubscriptionPickupPage(
            subscription: subscription,
            repository: _pickupRepository,
            preferredBranchId: context.read<BranchCubit>().state.selected?.id,
          ),
        ),
      );
      if (mounted) await cubit.load();
      if (mounted && collected == true) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.pickupRequestCollected)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _openingPickup = false;
          _pickupQrRefreshToken++;
        });
      }
    }
  }

  Future<void> _resumePendingPayment(SubscriptionCubit cubit) async {
    if (_openingPendingPayment ||
        cubit.state.loading ||
        cubit.state.loadError != null ||
        cubit.state.isMutating) {
      return;
    }
    final subscription = cubit.state.subscription;
    final plan = cubit.renewalPlan;
    if (subscription == null || !subscription.isPendingPayment) return;
    if (plan == null || !plan.price.isFinite || plan.price <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showAppToast(SnackBar(content: Text(S.paymentPreparationUnavailable)));
      return;
    }
    setState(() {
      _openingPendingPayment = true;
    });
    try {
      // Resume the existing unpaid row. Renew/subscribe would create another
      // subscription instead of recovering this customer's rejected attempt.
      await CardPaymentPage.pushForSubscription(
        context,
        subscriptionId: subscription.id,
        amount: plan.price,
        currency: plan.currencyCode,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(content: Text(S.paymentPreparationUnavailable)),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _openingPendingPayment = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SubscriptionCubit>();
    return Scaffold(
      appBar: AppBar(
        leading: _showDetails && !widget.initiallyShowingDetails
            ? CustomIconButton(
                tooltip: S.mySubscriptionsBack,
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _showDetails = false),
              )
            : const AppBackButton(),
        title: DesignText(
          S.planSubscriptionsTitle,
          page: 'subscription_details',
          label: 'mySubscription',
        ),
      ),
      backgroundColor: AppColor.surfaceColor,
      body: BlocBuilder<SubscriptionCubit, SubscriptionState>(
        builder: (context, state) {
          final subscription = state.subscription;
          // The page a customer is standing on stays up while it is being
          // re-read; only a page that has never been answered shows a spinner.
          if (state.loading && subscription == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (subscription == null && state.loadError != null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(S.couldNotLoadSubscription, textAlign: TextAlign.center),
                  SizedBox(height: AppSpacing.md),
                  CustomFilledButton(
                    onPressed: () => context.read<SubscriptionCubit>().load(),
                    child: DesignText(
                      S.retry,
                      page: 'subscription_details',
                      label: 'retry',
                    ),
                  ),
                ],
              ),
            );
          }
          if (subscription == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DesignText(
                    S.noSubscriptionYet,
                    page: 'subscription_details',
                    label: 'noSubscriptionYet',
                  ),
                  SizedBox(height: AppSpacing.md),
                  CustomFilledButton(
                    onPressed: () =>
                        Navigator.of(context)
                            .pushNamed(SubscriptionPlansPage.routeName),
                    child: DesignText(
                      S.browsePlans,
                      page: 'subscription_details',
                      label: 'browsePlans',
                    ),
                  ),
                ],
              ),
            );
          }
          if (!_showDetails) {
            return _MySubscriptionsOverview(
              subscriptions: state.subscriptions,
              plans: state.plans,
              onOpen: (item) {
                cubit.selectSubscription(item.id);
                setState(() => _showDetails = true);
              },
            );
          }
          return _SubscriptionBody(
            subscription: subscription,
            state: state,
            cubit: context.read<SubscriptionCubit>(),
            pickupRepository: _pickupRepository,
            pickupQrRefreshToken: _pickupQrRefreshToken,
            onPickup:
                _openingPickup ||
                    state.loading ||
                    state.loadError != null ||
                    state.isMutating
                ? null
                : () => _openPickup(cubit),
            onResumePayment:
                _openingPendingPayment ||
                    state.loading ||
                    state.loadError != null ||
                    state.isMutating
                ? null
                : () => _resumePendingPayment(cubit),
          );
        },
      ),
    );
  }
}

class _MySubscriptionsOverview extends StatelessWidget {
  const _MySubscriptionsOverview({
    required this.subscriptions,
    required this.plans,
    required this.onOpen,
  });

  final List<CustomerSubscription> subscriptions;
  final List<SubscriptionPlan> plans;
  final ValueChanged<CustomerSubscription> onOpen;

  @override
  Widget build(BuildContext context) {
    final plansById = {for (final plan in plans) plan.id: plan};
    final current = subscriptions.where((item) => item.isActive).toList();
    final pending = subscriptions
        .where((item) => item.isPendingPayment)
        .toList();
    final previous = subscriptions
        .where(
          (item) =>
              !item.isActive &&
              !item.isPendingPayment &&
              !{
                'cancelled',
                'canceled',
              }.contains(item.status.trim().toLowerCase()),
        )
        .toList();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppBreakpoints.readingColumnMaxWidth,
        ),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(S.mySubscription, style: AppFonts.semiBold20(context)),
            SizedBox(height: AppSpacing.xs),
            Text(
              S.mySubscriptionsIntro,
              style: AppFonts.regular14(context)
                  .copyWith(color: AppColor.textSecondary),
            ),
            SizedBox(height: AppSpacing.md),
            if (current.isEmpty && pending.isEmpty) ...[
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
                  child: Column(
                    children: [
                      Text(S.noSubscriptionYet),
                      SizedBox(height: AppSpacing.sm),
                      CustomFilledButton(
                        onPressed: () =>
                            Navigator.of(context)
                                .pushNamed(SubscriptionPlansPage.routeName),
                        child: Text(S.browsePlans),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: AppSpacing.sm),
            ],
            for (final item in current) ...[
              _subscriptionCard(
                item,
                plansById[item.planId]?.imageUrl,
                context,
              ),
              SizedBox(height: AppSpacing.sm),
            ],
            if (pending.isNotEmpty) ...[
              SizedBox(height: AppSpacing.xs),
              Text(
                S.pendingSubscriptionPayment,
                style: AppFonts.semiBold14(context),
              ),
              SizedBox(height: AppSpacing.xs),
              for (final item in pending) ...[
                _subscriptionCard(
                  item,
                  plansById[item.planId]?.imageUrl,
                  context,
                ),
                SizedBox(height: AppSpacing.sm),
              ],
            ],
            if (previous.isNotEmpty)
              Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                color: AppColor.cardSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.r16),
                  side: BorderSide(color: AppColor.borderColor),
                ),
                child: ExpansionTile(
                  title: Text(S.previousSubscriptions(previous.length)),
                  children: [
                    for (final item in previous)
                      _subscriptionCard(
                        item,
                        plansById[item.planId]?.imageUrl,
                        context,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _subscriptionCard(
    CustomerSubscription item,
    String? imageUrl,
    BuildContext context,
  ) {
    final total = item.cupsEntitled + item.cupsCarriedOver;
    final progress = total == 0
        ? 0.0
        : (item.availableCups / total).clamp(0.0, 1.0).toDouble();
    final hasImage = imageUrl != null && imageUrl.trim().isNotEmpty;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColor.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.r16),
        side: BorderSide(color: AppColor.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(item),
        borderRadius: BorderRadius.circular(AppRadius.r16),
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.r12),
                child: Container(
                  width: AppSizes.px56,
                  height: AppSizes.px56,
                  color: AppColor.primarySoft,
                  child: hasImage
                      ? DbImage(
                          image: imageUrl,
                          fit: BoxFit.cover,
                          width: AppSizes.px56,
                          height: AppSizes.px56,
                        )
                      : Icon(
                          AppIcons.coffee,
                          size: AppSizes.px24,
                          color: AppColor.primaryColor,
                        ),
                ),
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.planName, style: AppFonts.semiBold16(context)),
                    SizedBox(height: AppSpacing.xs),
                    Text('${S.subscriptionStatus}: ${item.statusLabel}'),
                    SizedBox(height: AppSpacing.xs),
                    Text(
                      S.remainingSubscriptionProducts(
                        item.availableCups,
                        total,
                      ),
                    ),
                    SizedBox(height: AppSpacing.xs),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: AppSizes.px6,
                        backgroundColor: AppColor.borderColor,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColor.primaryColor,
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.xs),
                    Text('${S.cupsUsed}: ${item.cupsUsed}'),
                    Text(
                      '${S.subscriptionPreorderReserved}: ${item.cupsReserved}',
                    ),
                    if (item.endsAt != null) ...[
                      SizedBox(height: AppSpacing.xs),
                      Text(
                        '${S.subscriptionEnd}: ${Formatters.date(item.endsAt!)}',
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left
                    : Icons.chevron_right,
                color: AppColor.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubscriptionBody extends StatelessWidget {
  const _SubscriptionBody({
    required this.subscription,
    required this.state,
    required this.cubit,
    required this.pickupRepository,
    required this.pickupQrRefreshToken,
    required this.onResumePayment,
    required this.onPickup,
  });

  final CustomerSubscription subscription;
  final SubscriptionState state;
  final SubscriptionCubit cubit;
  final SubscriptionPickupRepository pickupRepository;
  final int pickupQrRefreshToken;
  final VoidCallback? onResumePayment;
  final VoidCallback? onPickup;

  @override
  Widget build(BuildContext context) {
    // A write is in flight, so no button on this page can say what it would do.
    final busy = state.isMutating;
    final plan = cubit.renewalPlan;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppBreakpoints.readingColumnMaxWidth,
        ),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            if (state.loadError != null) ...[
              _StaleNotice(onRetry: () => cubit.load()),
              SizedBox(height: AppSpacing.md),
            ],
            _SubscriptionSummary(subscription: subscription, plan: plan),
            SizedBox(height: AppSpacing.md),
            if (subscription.isActive) ...[
              Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                color: AppColor.cardSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.r20),
                  side: BorderSide(color: AppColor.borderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: AppSizes.px40,
                            height: AppSizes.px40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColor.primarySoft,
                              borderRadius: BorderRadius.circular(
                                AppRadius.r12,
                              ),
                            ),
                            child: Icon(
                              AppIcons.repeat,
                              size: AppSizes.px20,
                              color: AppColor.primaryColor,
                            ),
                          ),
                          SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              S.pickupRequestIntro,
                              style: AppFonts.regular14(context)
                                  .copyWith(color: AppColor.textSecondary),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppSpacing.md),
                      CustomFilledButton(
                        onPressed: onPickup,
                        child: Text(S.pickupRequestTitle),
                      ),
                      _PickupRequestQrAction(
                        key: ValueKey(
                          '${subscription.id}:$pickupQrRefreshToken',
                        ),
                        subscriptionId: subscription.id,
                        repository: pickupRepository,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: AppSpacing.lg),
            ],
            _IncludedProductsQuota(
              subscription: subscription,
              plan: plan,
              state: state,
              onRetry: () => cubit.loadPlanProducts(subscription.planId),
            ),
            SizedBox(height: AppSpacing.lg),
            _SubscriptionFacts(subscription: subscription),
            SizedBox(height: AppSpacing.md),
            if (context.read<SubscriptionRepository>()
                is SubscriptionFiscalInvoiceDelivery) ...[
              _SubscriptionFiscalInvoices(
                subscriptionId: subscription.id,
                repository:
                    context.read<SubscriptionRepository>()
                        as SubscriptionFiscalInvoiceDelivery,
              ),
              SizedBox(height: AppSpacing.lg),
            ],
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              color: AppColor.cardSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.r16),
                side: BorderSide(color: AppColor.borderColor),
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                title: DesignText(
                  S.autoRenew,
                  page: 'subscription_details',
                  label: 'autoRenew',
                ),
                value: subscription.autoRenew,
                onChanged: subscription.isActive && !busy
                    ? (value) => _setAutoRenew(context, value)
                    : null,
              ),
            ),
            SizedBox(height: AppSpacing.md),
            if (subscription.isPendingPayment)
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  CustomFilledButton(
                    onPressed: onResumePayment,
                    child: Text(S.continueToPayment),
                  ),
                  CustomOutlinedButton(
                    onPressed: busy ? null : () => cubit.load(),
                    child: DesignText(
                      S.checkPaymentStatus,
                      page: 'subscription_details',
                      label: 'checkPaymentStatus',
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: CustomFilledButton.icon(
                      onPressed: busy ? null : () => _renew(context),
                      icon: const Icon(Icons.autorenew),
                      label: DesignText(
                        S.renew,
                        page: 'subscription_details',
                        label: 'renew',
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, AppSizes.px48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: CustomOutlinedButton.icon(
                      onPressed: subscription.isActive && !busy
                          ? () => _cancel(context)
                          : null,
                      icon: const Icon(Icons.close_rounded),
                      label: DesignText(
                        S.cancel,
                        page: 'subscription_details',
                        label: 'cancel',
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, AppSizes.px48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        foregroundColor: AppColor.errorColor,
                        side: BorderSide(
                          color: AppColor.errorColor.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            SizedBox(height: AppSpacing.lg),
            Text(S.usageHistory, style: AppFonts.semiBold16(context)),
            SizedBox(height: AppSpacing.xs),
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
                child: _UsageHistory(
                  state: state,
                  onRetry: () => cubit.loadUsage(subscription.id),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setAutoRenew(BuildContext context, bool value) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await cubit.setAutoRenew(value)) return;
    messenger.showAppToast(
      SnackBar(
        content: DesignText(
          S.couldNotSaveAutoRenew,
          page: 'subscription_details',
          label: 'couldNotSaveAutoRenew',
        ),
      ),
    );
  }

  /// Renews and pays for the new cycle.
  ///
  /// The subscription the payment is opened for is the row the renewal
  /// created: charging the id this page already held would pay off a cycle
  /// that is already spent. The amount comes from the plan the cubit can name,
  /// because an unknown plan is never charged as a free one.
  Future<void> _renew(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final renewed = await cubit.renew();
    if (renewed == null) {
      messenger.showAppToast(
        SnackBar(
          content: DesignText(
            S.couldNotRenewSubscription,
            page: 'subscription_details',
            label: 'couldNotRenewSubscription',
          ),
        ),
      );
      return;
    }
    final plan = cubit.renewalPlan;
    if (plan == null) {
      messenger.showAppToast(
        SnackBar(
          content: DesignText(
            S.couldNotPriceRenewal,
            page: 'subscription_details',
            label: 'couldNotPriceRenewal',
          ),
        ),
      );
      // The new row is real and unpaid, so the page is re-read rather than left
      // showing a subscription the customer cannot act on.
      await cubit.load();
      return;
    }
    if (!context.mounted) return;
    try {
      final quote = await context.read<SubscriptionRepository>().paymentQuote(
        subscriptionId: renewed.id,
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
        subscriptionId: renewed.id,
        amount: amount,
        currency: currency,
      );
    } catch (_) {
      if (!context.mounted) return;
      messenger.showAppToast(
        SnackBar(content: Text(S.subscriptionInvoiceConfigurationPending)),
      );
    }
  }

  Future<void> _cancel(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await cubit.cancel()) return;
    messenger.showAppToast(
      SnackBar(
        content: DesignText(
          S.couldNotCancelSubscription,
          page: 'subscription_details',
          label: 'couldNotCancelSubscription',
        ),
      ),
    );
  }
}

class _SubscriptionFiscalInvoices extends StatefulWidget {
  const _SubscriptionFiscalInvoices({
    required this.subscriptionId,
    required this.repository,
  });

  final String subscriptionId;
  final SubscriptionFiscalInvoiceDelivery repository;

  @override
  State<_SubscriptionFiscalInvoices> createState() =>
      _SubscriptionFiscalInvoicesState();
}

class _SubscriptionFiscalInvoicesState
    extends State<_SubscriptionFiscalInvoices> {
  late Future<List<Map<String, dynamic>>> _invoices;
  String? _busyDocument;

  @override
  void initState() {
    super.initState();
    _invoices = widget.repository.fiscalInvoices(widget.subscriptionId);
  }

  @override
  void didUpdateWidget(covariant _SubscriptionFiscalInvoices oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subscriptionId != widget.subscriptionId ||
        oldWidget.repository != widget.repository) {
      _invoices = widget.repository.fiscalInvoices(widget.subscriptionId);
    }
  }

  Future<void> _deliver(
    String documentId, {
    required bool adjustment,
    required String intent,
    String artifact = 'pdfa3_xml',
    String? documentNumber,
  }) async {
    if (_busyDocument != null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyDocument = documentId);
    try {
      final document = await widget.repository.fiscalDocument(
        documentId,
        adjustment: adjustment,
        intent: intent,
        artifact: artifact,
      );
      if (!mounted) return;
      final url = document == null
          ? null
          : artifact == 'xml'
          ? document['xml_signed_url']?.toString()
          : document['signed_url']?.toString();
      final uri = url == null ? null : Uri.tryParse(url);
      if (document == null || document['status'] != 'ready' || uri == null) {
        messenger.showAppToast(
          SnackBar(content: Text(S.invoiceDocumentUnavailable)),
        );
        return;
      }
      if (intent == 'share') {
        await SharePlus.instance.share(
          ShareParams(
            uri: uri,
            title: documentNumber ?? S.subscriptionFiscalInvoices,
            text: documentNumber,
          ),
        );
      } else if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        if (!mounted) return;
        messenger.showAppToast(
          SnackBar(content: Text(S.invoiceDownloadFailed)),
        );
      }
      if (document['history'] is List && mounted) {
        setState(() {
          _invoices = widget.repository.fiscalInvoices(widget.subscriptionId);
        });
      }
    } catch (_) {
      if (mounted) {
        messenger.showAppToast(
          SnackBar(content: Text(S.invoiceDownloadFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _busyDocument = null);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _invoices,
    builder: (context, snapshot) {
      return Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: AppColor.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.r16),
          side: BorderSide(color: AppColor.borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                S.subscriptionFiscalInvoices,
                style: AppFonts.semiBold16(context),
              ),
              SizedBox(height: AppSpacing.xs),
              if (snapshot.connectionState != ConnectionState.done)
                const LinearProgressIndicator()
              else if (snapshot.hasError)
                Row(
                  children: [
                    Expanded(child: Text(S.invoiceLoadFailed)),
                    CustomTextButton(
                      onPressed: () => setState(() {
                        _invoices = widget.repository.fiscalInvoices(
                          widget.subscriptionId,
                        );
                      }),
                      child: Text(S.retry),
                    ),
                  ],
                )
              else if (snapshot.data?.isEmpty ?? true)
                Text(S.invoicePending)
              else
                for (final invoice in snapshot.data!) ...[
                  _documentRow(
                    id: '${invoice['invoice_id'] ?? ''}',
                    number: '${invoice['invoice_number'] ?? ''}',
                    type: S.invoiceNumber,
                    status: '${invoice['document_status'] ?? 'pending'}',
                    adjustment: false,
                    history: _history(invoice['delivery_history']),
                  ),
                  for (final rawAdjustment
                      in (invoice['adjustments'] is List
                          ? invoice['adjustments'] as List
                          : const []))
                    if (rawAdjustment is Map)
                      _documentRow(
                        id: '${rawAdjustment['adjustment_id'] ?? ''}',
                        number: '${rawAdjustment['adjustment_number'] ?? ''}',
                        type: _adjustmentLabel(
                          '${rawAdjustment['document_type'] ?? ''}',
                        ),
                        status:
                            '${rawAdjustment['document_status'] ?? 'pending'}',
                        adjustment: true,
                        history: _history(rawAdjustment['delivery_history']),
                      ),
                  Divider(color: AppColor.borderColor),
                ],
            ],
          ),
        ),
      );
    },
  );

  Widget _documentRow({
    required String id,
    required String number,
    required String type,
    required String status,
    required bool adjustment,
    required List<Map<String, dynamic>> history,
  }) => Padding(
    padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$type · $number'),
        Text('${S.invoiceDocumentStatus}: ${S.invoiceStateLabel(status)}'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CustomTextButton(
              onPressed: _busyDocument == null
                  ? () => _deliver(
                      id,
                      adjustment: adjustment,
                      intent: 'view',
                      documentNumber: number,
                    )
                  : null,
              child: Text(S.viewInvoiceDocument),
            ),
            CustomTextButton(
              onPressed: _busyDocument == null
                  ? () => _deliver(
                      id,
                      adjustment: adjustment,
                      intent: 'download',
                      documentNumber: number,
                    )
                  : null,
              child: Text(S.downloadInvoice),
            ),
            CustomTextButton(
              onPressed: _busyDocument == null
                  ? () => _deliver(
                      id,
                      adjustment: adjustment,
                      intent: 'share',
                      documentNumber: number,
                    )
                  : null,
              child: Text(S.shareReceipt),
            ),
            CustomTextButton(
              onPressed: _busyDocument == null
                  ? () => _deliver(
                      id,
                      adjustment: adjustment,
                      intent: 'print',
                      documentNumber: number,
                    )
                  : null,
              child: Text(S.invoicePrint),
            ),
            CustomTextButton(
              onPressed: _busyDocument == null
                  ? () => _deliver(
                      id,
                      adjustment: adjustment,
                      intent: 'download',
                      artifact: 'xml',
                      documentNumber: number,
                    )
                  : null,
              child: Text(S.invoiceDownloadXml),
            ),
          ],
        ),
        if (history.isNotEmpty) ...[
          SizedBox(height: AppSpacing.xs),
          Text(S.invoiceDeliveryHistory),
          for (final event in history.take(2)) Text(_deliveryEventLabel(event)),
        ],
      ],
    ),
  );

  String _adjustmentLabel(String value) => switch (value.toLowerCase()) {
    'credit_note' => S.invoiceCreditNote,
    'debit_note' => S.invoiceDebitNote,
    _ => value,
  };

  List<Map<String, dynamic>> _history(dynamic raw) =>
      (raw is List ? raw : const [])
          .whereType<Map>()
          .map((event) => Map<String, dynamic>.from(event))
          .toList(growable: false);

  String _deliveryEventLabel(Map<String, dynamic> event) {
    final intent = switch (event['intent']) {
      'download' => S.invoiceDeliveryDownload,
      'share' => S.invoiceDeliveryShare,
      'print' => S.invoiceDeliveryPrint,
      _ => S.invoiceDeliveryView,
    };
    final date = DateTime.tryParse('${event['created_at'] ?? ''}');
    final timestamp = date == null
        ? ''
        : date
              .toLocal()
              .toIso8601String()
              .replaceFirst('T', ' ')
              .substring(0, 16);
    return '$intent · ${S.invoiceDeliveryAuthorized}${timestamp.isEmpty ? '' : ' · $timestamp'}';
  }
}

class _PickupRequestQrAction extends StatefulWidget {
  const _PickupRequestQrAction({
    super.key,
    required this.subscriptionId,
    required this.repository,
  });

  final String subscriptionId;
  final SubscriptionPickupRepository repository;

  @override
  State<_PickupRequestQrAction> createState() => _PickupRequestQrActionState();
}

class _PickupRequestQrActionState extends State<_PickupRequestQrAction>
    with WidgetsBindingObserver {
  SubscriptionPickupRequest? _request;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant _PickupRequestQrAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subscriptionId != widget.subscriptionId ||
        oldWidget.repository != widget.repository) {
      unawaited(_load());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  @override
  void dispose() {
    ++_generation;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    try {
      final history = await widget.repository.history(widget.subscriptionId);
      final active = history.where((item) => item.isOpen).firstOrNull;
      if (!mounted || generation != _generation) return;
      setState(() => _request = active);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _request = null);
    }
  }

  Future<void> _showQr(SubscriptionPickupRequest request) async {
    final code = _numericPickupCode(request.pickupCode!);
    if (code == null) return;
    final size = (MediaQuery.sizeOf(context).width - AppSizes.px96)
        .clamp(128.0, 224.0)
        .toDouble();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.pickupRequestCode),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColor.whiteColor,
                borderRadius: BorderRadius.circular(AppRadius.r16),
                border: Border.all(color: AppColor.borderColor),
              ),
              child: CustomPaint(
                size: Size.square(size),
                painter: _PickupRequestQrPainter(code),
              ),
            ),
            SizedBox(height: AppSpacing.md),
            SelectableText(
              code,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: AppFonts.bold20(context)
                  .copyWith(color: AppColor.primaryColor, letterSpacing: 2),
            ),
          ],
        ),
        actions: [
          CustomTextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(S.ok),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final request = _request;
    final canShowQr = request?.status == 'ready' && request?.pickupCode != null;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: CustomOutlinedButton.icon(
        onPressed: canShowQr ? () => _showQr(request!) : null,
        icon: const Icon(Icons.qr_code_2_rounded),
        label: Text(S.showQrCode),
      ),
    );
  }
}

String? _numericPickupCode(String code) {
  final value = int.tryParse(code.trim(), radix: 16);
  if (value == null || value < 0 || value > 0xffffffff) return null;
  return value.toString().padLeft(10, '0');
}

class _PickupRequestQrPainter extends CustomPainter {
  _PickupRequestQrPainter(String code)
    : _image = QrImage(
        QrCode.fromData(data: code, errorCorrectLevel: QrErrorCorrectLevel.M),
      );

  final QrImage _image;

  @override
  void paint(Canvas canvas, Size size) {
    final moduleSize = size.width / (_image.moduleCount + 8);
    final quietZone = moduleSize * 4;
    final paint = Paint()..color = AppColor.blackColor;
    for (var row = 0; row < _image.moduleCount; row++) {
      for (var column = 0; column < _image.moduleCount; column++) {
        if (_image.isDark(row, column)) {
          canvas.drawRect(
            Rect.fromLTWH(
              quietZone + column * moduleSize,
              quietZone + row * moduleSize,
              moduleSize,
              moduleSize,
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PickupRequestQrPainter oldDelegate) =>
      oldDelegate._image != _image;
}

class _SubscriptionSummary extends StatelessWidget {
  const _SubscriptionSummary({required this.subscription, this.plan});

  final CustomerSubscription subscription;
  final SubscriptionPlan? plan;

  @override
  Widget build(BuildContext context) {
    final total = subscription.cupsEntitled + subscription.cupsCarriedOver;
    final progress = total == 0
        ? 0.0
        : (subscription.availableCups / total).clamp(0.0, 1.0).toDouble();
    final imageUrl = plan?.imageUrl;
    final hasImage = imageUrl != null && imageUrl.trim().isNotEmpty;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.r20),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [AppColor.primaryColor, AppColor.primaryColorEnd],
          ),
          borderRadius: BorderRadius.circular(AppRadius.r20),
          border: Border.all(
            color: AppColor.whiteColor.withValues(alpha: 0.16),
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _SubscriptionCardPatternPainter()),
              ),
            ),
            PositionedDirectional(
              top: -AppSizes.px48 * 1.4,
              end: -AppSizes.px48 * 1.2,
              child: IgnorePointer(
                child: Container(
                  width: AppSizes.px48 * 4,
                  height: AppSizes.px48 * 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColor.whiteColor.withValues(alpha: 0.12),
                        AppColor.whiteColor.withValues(alpha: 0.025),
                      ],
                    ),
                    border: Border.all(
                      color: AppColor.whiteColor.withValues(alpha: 0.15),
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: -AppSizes.px48 * 0.8,
              end: -AppSizes.px48 * 0.55,
              child: IgnorePointer(
                child: Container(
                  width: AppSizes.px48 * 2.7,
                  height: AppSizes.px48 * 2.7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColor.whiteColor.withValues(alpha: 0.14),
                      width: AppSizes.px1,
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              bottom: -AppSizes.px48 - AppSpacing.md,
              start: -AppSizes.px48 * 0.9,
              child: IgnorePointer(
                child: Container(
                  width: AppSizes.px48 * 2.5,
                  height: AppSizes.px48 * 2.5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColor.whiteColor.withValues(alpha: 0.05),
                    border: Border.all(
                      color: AppColor.whiteColor.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.r12),
                        child: Container(
                          width: AppSizes.px56,
                          height: AppSizes.px56,
                          color: AppColor.onPrimarySurface,
                          child: hasImage
                              ? DbImage(
                                  image: imageUrl,
                                  fit: BoxFit.cover,
                                  width: AppSizes.px56,
                                  height: AppSizes.px56,
                                )
                              : const Icon(
                                  AppIcons.coffee,
                                  size: AppSizes.px24,
                                  color: AppColor.whiteColor,
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              subscription.planName,
                              style: AppFonts.semiBold18(context)
                                  .copyWith(color: AppColor.whiteColor),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: AppColor.onPrimarySurface,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: Text(
                                subscription.statusLabel,
                                style: AppFonts.semiBold12(context)
                                    .copyWith(color: AppColor.whiteColor),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    S.availableCups,
                    style: AppFonts.regular12(context)
                        .copyWith(color: AppColor.whiteMuted),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '${subscription.availableCups} / $total',
                        style: AppFonts.bold28(context)
                            .copyWith(color: AppColor.whiteColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: AppSizes.px6,
                      backgroundColor: AppColor.onPrimarySurface,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColor.whiteColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: _SubscriptionSummaryStat(
                          label: S.cupsUsed,
                          value: '${subscription.cupsUsed}',
                        ),
                      ),
                      Container(
                        width: AppSizes.px1,
                        height: AppSizes.px32,
                        color: AppColor.onPrimarySurface,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: AppSpacing.md,
                          ),
                          child: _SubscriptionSummaryStat(
                            label: S.subscriptionPreorderReserved,
                            value: '${subscription.cupsReserved}',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubscriptionSummaryStat extends StatelessWidget {
  const _SubscriptionSummaryStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: AppFonts.regular12(context).copyWith(color: AppColor.whiteMuted),
      ),
      const SizedBox(height: AppSpacing.xxs),
      Text(
        value,
        style: AppFonts.semiBold14(context)
            .copyWith(color: AppColor.whiteColor),
      ),
    ],
  );
}

class _SubscriptionCardPatternPainter extends CustomPainter {
  const _SubscriptionCardPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppSizes.px1
      ..color = AppColor.whiteColor.withValues(alpha: 0.11);
    final center = Offset(size.width * 1.02, size.height * 0.12);
    for (final radius in [size.width * 0.24, size.width * 0.31]) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        1.25,
        2.0,
        false,
        linePaint,
      );
    }

    final dotPaint = Paint()
      ..color = AppColor.whiteColor.withValues(alpha: 0.22);
    final dots = [
      Offset(size.width * 0.78, size.height * 0.23),
      Offset(size.width * 0.84, size.height * 0.29),
      Offset(size.width * 0.91, size.height * 0.21),
    ];
    for (final dot in dots) {
      canvas.drawCircle(dot, AppSizes.px2, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SubscriptionCardPatternPainter oldDelegate) =>
      false;
}

class _IncludedProductsQuota extends StatelessWidget {
  const _IncludedProductsQuota({
    required this.subscription,
    required this.plan,
    required this.state,
    required this.onRetry,
  });

  final CustomerSubscription subscription;
  final SubscriptionPlan? plan;
  final SubscriptionState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final products = state.planProducts;
    final coversAll = plan?.productScope == 'all';
    if (coversAll && (products == null || products.isEmpty)) {
      final total = subscription.cupsEntitled + subscription.cupsCarriedOver;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(S.includedProductsAndQuota, style: AppFonts.semiBold16(context)),
          SizedBox(height: AppSpacing.xs),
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
                  Container(
                    width: AppSizes.px40,
                    height: AppSizes.px40,
                    decoration: BoxDecoration(
                      color: AppColor.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.r10),
                    ),
                    child: Icon(
                      AppIcons.coffee,
                      size: AppSizes.px20,
                      color: AppColor.primaryColor,
                    ),
                  ),
                  SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.allProducts,
                          style: AppFonts.semiBold14(context),
                        ),
                        SizedBox(height: AppSpacing.xs),
                        Text(
                          S.allProductsCoveredHint,
                          style: AppFonts.regular12(context)
                              .copyWith(color: AppColor.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColor.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${subscription.availableCups}/$total',
                      style: AppFonts.semiBold12(context)
                          .copyWith(color: AppColor.primaryColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (state.planProductsError == null &&
        products != null &&
        products.isEmpty) {
      return const SizedBox.shrink();
    }

    final usageByProduct = <String, int>{};
    for (final entry in state.usage ?? const <SubscriptionUsage>[]) {
      final productId = entry.productId;
      if (productId != null && productId.isNotEmpty) {
        usageByProduct[productId] =
            (usageByProduct[productId] ?? 0) + entry.quantity;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(S.includedProductsAndQuota, style: AppFonts.semiBold16(context)),
        SizedBox(height: AppSpacing.xs),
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
            child: state.planProductsError != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        S.couldNotLoadPlanProducts,
                        style: AppFonts.regular14(context),
                      ),
                      CustomTextButton(
                        onPressed: onRetry,
                        child: Text(S.retry),
                      ),
                    ],
                  )
                : products == null
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      for (var i = 0; i < products.length; i++) ...[
                        _ProductQuotaRow(
                          product: products[i],
                          used: usageByProduct[products[i].id] ?? 0,
                          subscriptionAvailable: subscription.availableCups,
                        ),
                        if (i < products.length - 1)
                          Divider(
                            height: AppSpacing.lg,
                            color: AppColor.borderColor,
                          ),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _ProductQuotaRow extends StatelessWidget {
  const _ProductQuotaRow({
    required this.product,
    required this.used,
    required this.subscriptionAvailable,
  });

  final SubscriptionPlanProduct product;
  final int used;
  final int subscriptionAvailable;

  @override
  Widget build(BuildContext context) {
    final allowed = product.quantity > 0 ? product.quantity : 1;
    final remaining = subscriptionAvailable <= 0
        ? 0
        : (allowed - used).clamp(0, allowed);
    final progress = allowed == 0
        ? 0.0
        : (remaining / allowed).clamp(0.0, 1.0).toDouble();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.r10),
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
              Text(
                product.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.semiBold14(context),
              ),
              SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: AppSizes.px6,
                  backgroundColor: AppColor.borderColor,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    remaining > 0 ? AppColor.primaryColor : AppColor.greyColor,
                  ),
                ),
              ),
              SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  _QuotaBadge(
                    label: '${S.allowedConsumption}: $allowed',
                    background: AppColor.surfaceColor,
                    foreground: AppColor.textPrimary,
                  ),
                  _QuotaBadge(
                    label: '${S.consumedCount}: $used',
                    background: AppColor.surfaceColor,
                    foreground: AppColor.textSecondary,
                  ),
                  _QuotaBadge(
                    label: '${S.remainingCount}: $remaining',
                    background: remaining > 0
                        ? AppColor.primarySoft
                        : AppColor.lightGreyColor,
                    foreground: remaining > 0
                        ? AppColor.primaryColor
                        : AppColor.greyColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuotaBadge extends StatelessWidget {
  const _QuotaBadge({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: AppFonts.semiBold12(context).copyWith(color: foreground),
      ),
    );
  }
}

class _SubscriptionFacts extends StatelessWidget {
  const _SubscriptionFacts({required this.subscription});

  final CustomerSubscription subscription;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: AppColor.cardSurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.r16),
      side: BorderSide(color: AppColor.borderColor),
    ),
    child: Padding(
      padding: EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (subscription.startsAt != null)
            SubscriptionDetailRow(
              label: S.subscriptionStart,
              value: Formatters.date(subscription.startsAt!),
            ),
          if (subscription.endsAt != null)
            SubscriptionDetailRow(
              label: S.subscriptionEnd,
              value: Formatters.date(subscription.endsAt!),
            ),
          SubscriptionDetailRow(
            label: S.cupsCarriedOver,
            value: '${subscription.cupsCarriedOver}',
          ),
          SubscriptionDetailRow(
            label: S.extraCredit,
            value: Formatters.amount(subscription.bonusBalance),
          ),
          if (subscription.bonusExpiresAt != null)
            SubscriptionDetailRow(
              label: S.creditExpires,
              value: Formatters.date(subscription.bonusExpiresAt!),
            ),
        ],
      ),
    ),
  );
}

/// A re-read that failed while the page still holds the answer from before.
///
/// The rows stay on screen - they are the customer's own facts - and the
/// banner says the page may not be current and offers the retry that a
/// replaced screen would have hidden.
class _StaleNotice extends StatelessWidget {
  const _StaleNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColor.primarySoft,
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              S.subscriptionOutdated,
              style: AppFonts.regular14(context),
            ),
          ),
          Semantics(
            button: true,
            label: S.retry,
            child: Material(
              color: AppColor.transparent,
              child: CustomTextButton(
                onPressed: onRetry,
                child: DesignText(
                  S.retry,
                  page: 'subscription_details',
                  label: 'retry',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The cups already spent.
///
/// "Not read yet" and "read, nothing there" are shown apart, so an empty
/// history never looks like a spinner that never stops.
class _UsageHistory extends StatefulWidget {
  const _UsageHistory({required this.state, required this.onRetry});

  final SubscriptionState state;
  final VoidCallback onRetry;

  @override
  State<_UsageHistory> createState() => _UsageHistoryState();
}

class _UsageHistoryState extends State<_UsageHistory> {
  static const _initialVisibleCount = 3;
  bool _showAll = false;

  @override
  void didUpdateWidget(covariant _UsageHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.state.usage, widget.state.usage)) {
      _showAll = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.state.usageError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(S.couldNotLoadUsage, style: AppFonts.regular14(context)),
          CustomTextButton(
            onPressed: widget.onRetry,
            child: DesignText(
              S.retry,
              page: 'subscription_details',
              label: 'retry',
            ),
          ),
        ],
      );
    }
    final usage = widget.state.usage;
    if (usage == null) {
      return Padding(
        padding: EdgeInsets.all(AppSpacing.sm),
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    if (usage.isEmpty) {
      return DesignText(
        S.noUsageYet,
        page: 'subscription_details',
        label: 'noUsageYet',
      );
    }
    final visibleCount = _showAll
        ? usage.length
        : usage.length.clamp(0, _initialVisibleCount).toInt();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in usage.take(visibleCount)) _UsageRow(entry: entry),
        if (usage.length > _initialVisibleCount && !_showAll) ...[
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CustomTextButton(
              onPressed: () => setState(() => _showAll = true),
              child: Text(S.viewMore),
            ),
          ),
        ],
      ],
    );
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow({required this.entry});

  final SubscriptionUsage entry;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(entry.title),
      subtitle: Text(S.cupsCount(entry.quantity)),
      trailing: entry.createdAt == null
          ? null
          : Text(
              Formatters.date(entry.createdAt!),
              style: AppFonts.regular14(context),
            ),
    );
  }
}
