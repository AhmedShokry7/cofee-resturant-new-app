import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/tokens.dart';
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

/// One customer entry point for plan entitlements and recurring product orders.
class MySubscriptionsPage extends StatefulWidget {
  const MySubscriptionsPage({
    super.key,
    this.requestTimeout = const Duration(seconds: 15),
  });

  static const routeName = '/my-subscriptions';

  final Duration requestTimeout;

  @override
  State<MySubscriptionsPage> createState() => _MySubscriptionsPageState();
}

class _MySubscriptionsPageState extends State<MySubscriptionsPage>
    with WidgetsBindingObserver {
  late Future<
    ({List<CustomerSubscription> plans, List<ProductSubscription> products})
  >
  _load;
  CustomerSubscriptionRealtimeFeed? _liveUpdates;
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
    if (!SupabaseService.isReady ||
        SupabaseService.client.auth.currentUser == null ||
        _liveUpdates != null) {
      return;
    }
    final feed = CustomerSubscriptionRealtimeFeed(
      client: SupabaseService.client,
    );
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
      setState(() => _load = next);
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
      body:
          FutureBuilder<
            ({
              List<CustomerSubscription> plans,
              List<ProductSubscription> products,
            })
          >(
            future: _load,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        S.couldNotLoadSubscription,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      CustomFilledButton(
                        onPressed: _refresh,
                        child: Text(S.retry),
                      ),
                    ],
                  ),
                );
              }
              bool visible(String status) => !{
                'cancelled',
                'canceled',
                'expired',
              }.contains(status.trim().toLowerCase());
              final plans = snapshot.data!.plans
                  .where((item) => visible(item.status))
                  .toList();
              final products = snapshot.data!.products
                  .where((item) => visible(item.status))
                  .toList();
              final previousPlans = snapshot.data!.plans
                  .where((item) => !visible(item.status))
                  .toList();
              final previousProducts = snapshot.data!.products
                  .where((item) => !visible(item.status))
                  .toList();
              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    Text(
                      S.allMySubscriptionsIntro,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _SectionTitle(
                      title: _ar ? 'اشتراكات الباقات' : 'Plan subscriptions',
                      count: plans.length,
                    ),
                    if (plans.isEmpty)
                      _EmptySubscriptionSection(
                        label: S.noSubscriptionYet,
                        action: S.browsePlans,
                        onTap: () => _open(SubscriptionPlansPage.routeName),
                      ),
                    for (final item in plans)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.local_cafe_outlined),
                          title: Text(item.planName),
                          subtitle: Text(
                            '${item.statusLabel} · ${_ar ? 'المتاح' : 'Available'}: ${item.availableCups} / ${item.cupsEntitled + item.cupsCarriedOver}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _open(
                            SubscriptionDetailsPage.routeName,
                            arguments: item.id,
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    _SectionTitle(
                      title: _ar
                          ? 'اشتراكات المنتجات الدورية'
                          : 'Recurring product subscriptions',
                      count: products.length,
                    ),
                    if (products.isEmpty)
                      _EmptySubscriptionSection(
                        label: S.noProductSubscriptionsYet,
                        action: S.newProductSubscription,
                        onTap: () =>
                            _open(ProductSubscriptionFormPage.routeName),
                      ),
                    for (final item in products)
                      ProductSubscriptionSummaryCard(
                        subscription: item,
                        onOpen: () => _open(
                          MyProductSubscriptionsPage.routeName,
                          arguments: item.id,
                        ),
                      ),
                    if (previousPlans.isNotEmpty ||
                        previousProducts.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Card(
                        child: ExpansionTile(
                          title: Text(
                            S.previousSubscriptions(
                              previousPlans.length + previousProducts.length,
                            ),
                          ),
                          children: [
                            for (final item in previousPlans)
                              ListTile(
                                title: Text(item.planName),
                                subtitle: Text(item.statusLabel),
                                onTap: () => _open(
                                  SubscriptionDetailsPage.routeName,
                                  arguments: item.id,
                                ),
                              ),
                            for (final item in previousProducts)
                              ListTile(
                                title: Text(
                                  item.name ?? S.productSubscriptions,
                                ),
                                subtitle: Text(item.status),
                                onTap: () => _open(
                                  MyProductSubscriptionsPage.routeName,
                                  arguments: item.id,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
    ),
  );

  bool get _ar => AppLocale.instance.isArabic;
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

class _EmptySubscriptionSection extends StatelessWidget {
  const _EmptySubscriptionSection({
    required this.label,
    required this.action,
    required this.onTap,
  });
  final String label;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          const SizedBox(height: AppSpacing.xs),
          CustomTextButton(onPressed: onTap, child: Text(action)),
        ],
      ),
    ),
  );
}
