import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';
import 'package:new_coffee/features/product_subscriptions/data/repositories/product_subscription_repository.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/views/my_product_subscriptions_page.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/views/product_subscription_form_page.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/customer_subscription_realtime_feed.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_details_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plans_page.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';
import 'package:new_coffee/shared/widgets/auth_guard.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/views/product_subscription_summary_card.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/shared/widgets/page_tabs.dart';

typedef _SubscriptionOverview = ({
  List<CustomerSubscription> plans,
  List<ProductSubscription> products,
});

/// One customer entry point for plan entitlements and recurring product orders.
class MySubscriptionsPage extends StatefulWidget {
  const MySubscriptionsPage({
    super.key,
    this.requestTimeout = const Duration(seconds: 15),
    this.liveUpdatesFactory,
  });

  static const routeName = '/my-subscriptions';

  final Duration requestTimeout;
  final CustomerSubscriptionLiveUpdates Function()? liveUpdatesFactory;

  @override
  State<MySubscriptionsPage> createState() => _MySubscriptionsPageState();
}

class _MySubscriptionsPageState extends State<MySubscriptionsPage>
    with WidgetsBindingObserver {
  late Future<
    ({List<CustomerSubscription> plans, List<ProductSubscription> products})
  >
  _load;
  CustomerSubscriptionLiveUpdates? _liveUpdates;
  Future<void>? _refreshInFlight;
  bool _refreshQueued = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load = _read();
    _bindLiveUpdates();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  void _bindLiveUpdates() {
    if (_liveUpdates != null) return;
    final feed =
        widget.liveUpdatesFactory?.call() ??
        (SupabaseService.isReady &&
                SupabaseService.client.auth.currentUser != null
            ? CustomerSubscriptionRealtimeFeed(client: SupabaseService.client)
            : null);
    if (feed == null) return;
    _liveUpdates = feed;
    feed.start(
      onChanged: () => unawaited(_refresh()),
      onIdentityChanged: () => unawaited(_handleIdentityChange()),
    );
  }

  Future<void> _handleIdentityChange() async {
    await _discardLiveUpdates();
    if (!mounted) return;
    _bindLiveUpdates();
    await _refresh();
  }

  Future<void> _discardLiveUpdates() async {
    final feed = _liveUpdates;
    _liveUpdates = null;
    await feed?.dispose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_discardLiveUpdates());
    super.dispose();
  }

  Future<
    ({List<CustomerSubscription> plans, List<ProductSubscription> products})
  >
  _read() async {
    final plansRepository = context.read<SubscriptionRepository>();
    final productsRepository = context.read<ProductSubscriptionReader>();
    final result = await Future.wait<Object>([
      plansRepository.mySubscriptions().timeout(widget.requestTimeout),
      productsRepository.listMine().timeout(widget.requestTimeout),
    ]);
    return (
      plans: result[0] as List<CustomerSubscription>,
      products: result[1] as List<ProductSubscription>,
    );
  }

  Future<void> _refresh() {
    if (!mounted) return Future<void>.value();
    _refreshQueued = true;
    final running = _refreshInFlight;
    if (running != null) return running;
    final next = _drainRefreshes();
    _refreshInFlight = next;
    return next.whenComplete(() {
      if (identical(_refreshInFlight, next)) _refreshInFlight = null;
      if (_refreshQueued && mounted) unawaited(_refresh());
    });
  }

  Future<void> _drainRefreshes() async {
    while (_refreshQueued && mounted) {
      _refreshQueued = false;
      final next = _read();
      // An assignment expression returns `next` (a Future). setState must
      // receive a synchronous void callback, including on a realtime join.
      setState(() {
        _load = next;
      });
      // FutureBuilder displays the localized failure/retry state. Returning
      // the same failed Future to RefreshIndicator would surface an uncaught
      // navigation-level error on top of that state.
      try {
        await next;
      } catch (_) {
        // The body remains responsible for the customer-facing error.
      }
    }
  }

  Future<void> _open(String route, {Object? arguments}) async {
    final navigator = Navigator.of(context);
    await _discardLiveUpdates();
    if (!mounted) return;
    try {
      await navigator.pushNamed(route, arguments: arguments);
    } finally {
      if (mounted) {
        _bindLiveUpdates();
        await _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) => AuthGuard(
    child: Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(S.mySubscription),
      ),
      body: FutureBuilder<_SubscriptionOverview>(
        future: _load,
        builder: (context, snapshot) => SwipeTabs(
          labels: [
            S.subscriptionPlansTab,
            S.subscriptionProductsTab,
            S.subscriptionHistoryTab,
          ],
          children: [
            for (var tab = 0; tab < 3; tab++)
              _subscriptionTab(context, snapshot, tab),
          ],
        ),
      ),
    ),
  );

  Widget _subscriptionTab(
    BuildContext context,
    AsyncSnapshot<_SubscriptionOverview> snapshot,
    int tab,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return EmptyState(
        icon: AppIcons.repeat,
        title: S.couldNotLoadSubscription,
        actionLabel: S.retry,
        onAction: _refresh,
      );
    }
    bool active(String status) => !{
      'cancelled',
      'canceled',
      'expired',
    }.contains(status.trim().toLowerCase());
    final data = snapshot.data!;
    final plans = data.plans.where((s) => active(s.status)).toList();
    final products = data.products.where((s) => active(s.status)).toList();
    final previousPlans = data.plans.where((s) => !active(s.status)).toList();
    final previousProducts = data.products
        .where((s) => !active(s.status))
        .toList();
    Widget empty(String title, {String? actionLabel, VoidCallback? onAction}) =>
        RefreshIndicator(
          onRefresh: _refresh,
          child: EmptyState(
            icon: AppIcons.repeat,
            title: title,
            action: actionLabel == null
                ? null
                : CustomBtn(text: actionLabel, onPressed: onAction),
          ),
        );
    if (tab == 0 && plans.isEmpty) {
      return empty(
        S.noSubscriptionYet,
        actionLabel: S.browsePlans,
        onAction: () => _open(SubscriptionPlansPage.routeName),
      );
    }
    if (tab == 1 && products.isEmpty) {
      return empty(
        S.noProductSubscriptionsYet,
        actionLabel: S.newProductSubscription,
        onAction: () => _open(ProductSubscriptionFormPage.routeName),
      );
    }
    if (tab == 2 && previousPlans.isEmpty && previousProducts.isEmpty) {
      return empty(S.noPreviousSubscriptions);
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        key: PageStorageKey('my-subscriptions-$tab'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          if (tab == 0) ...[
            _SectionTitle(title: S.planSubscriptionsTitle, count: plans.length),
            for (final item in plans) ...[
              _PlanSubscriptionCard(
                item: item,
                onTap: () => _open(
                  SubscriptionDetailsPage.routeName,
                  arguments: item.id,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
          if (tab == 1) ...[
            _SectionTitle(
              title: S.productSubscriptions,
              count: products.length,
            ),
            for (final item in products)
              ProductSubscriptionSummaryCard(
                subscription: item,
                onOpen: () => _open(
                  MyProductSubscriptionsPage.routeName,
                  arguments: item.id,
                ),
              ),
          ],
          if (tab == 2) ...[
            if (previousPlans.isNotEmpty)
              _SectionTitle(
                title: S.planSubscriptionsTitle,
                count: previousPlans.length,
              ),
            for (final item in previousPlans)
              Card(
                child: ListTile(
                  title: Text(item.planName),
                  subtitle: Text(item.statusLabel),
                  onTap: () => _open(
                    SubscriptionDetailsPage.routeName,
                    arguments: item.id,
                  ),
                ),
              ),
            if (previousProducts.isNotEmpty)
              _SectionTitle(
                title: S.productSubscriptions,
                count: previousProducts.length,
              ),
            for (final item in previousProducts)
              Card(
                child: ListTile(
                  title: Text(item.name ?? S.productSubscriptions),
                  subtitle: Text(item.status),
                  onTap: () => _open(
                    MyProductSubscriptionsPage.routeName,
                    arguments: item.id,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// One plan subscription as a balance card: what is left is the loudest
/// number on it, because that is the only figure the customer came for.
class _PlanSubscriptionCard extends StatelessWidget {
  const _PlanSubscriptionCard({required this.item, required this.onTap});

  final CustomerSubscription item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = item.cupsEntitled + item.cupsCarriedOver;
    final progress = total == 0
        ? 0.0
        : (item.availableCups / total).clamp(0.0, 1.0).toDouble();
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.planName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(AppSpacing.lg),
                    ),
                    child: Text(
                      item.statusLabel,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${item.availableCups}',
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  SizedBox(width: AppSpacing.xs),
                  Padding(
                    padding: EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Text(
                      '/ $total ${AppLocale.instance.isArabic ? 'أكواب متاحة' : 'cups available'}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.xs),
                child: LinearProgressIndicator(value: progress, minHeight: 8),
              ),
              if (item.endsAt != null) ...[
                SizedBox(height: AppSpacing.xs),
                Text(
                  '${S.subscriptionEnd}: ${MaterialLocalizations.of(context).formatShortDate(item.endsAt!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count});
  final String title;
  final int count;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        Text('$count', style: Theme.of(context).textTheme.labelLarge),
      ],
    ),
  );
}
