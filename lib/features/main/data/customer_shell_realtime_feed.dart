import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:new_coffee/features/main/presentation/manager/main/main_cubit.dart';

/// What an event means to the Customer app. Business rows are never applied
/// from a Realtime payload; they only select an authoritative repository read.
enum CustomerShellRealtimeEffect {
  tab,
  storefront,
  profile,
  addresses,
  loyalty,
}

@immutable
class CustomerShellRealtimeBinding {
  const CustomerShellRealtimeBinding({
    required this.schema,
    required this.table,
    required this.effect,
    this.filterColumn,
    this.filterValue,
  });

  final String schema;
  final String table;
  final CustomerShellRealtimeEffect effect;
  final String? filterColumn;
  final String? filterValue;

  String get qualifiedName => '$schema.$table';

  @override
  bool operator ==(Object other) =>
      other is CustomerShellRealtimeBinding &&
      schema == other.schema &&
      table == other.table &&
      effect == other.effect &&
      filterColumn == other.filterColumn &&
      filterValue == other.filterValue;

  @override
  int get hashCode =>
      Object.hash(schema, table, effect, filterColumn, filterValue);
}

/// Table dependencies for one visible shell tab. Private subscriptions always
/// carry the current customer's row key where the table has one; the two cart
/// child tables rely on their existing owner-through-parent RLS policies.
@immutable
class CustomerShellRealtimePlan {
  const CustomerShellRealtimePlan._();

  static List<CustomerShellRealtimeBinding> forTab(
    MainTab tab, {
    required String? branchId,
    required String? userId,
  }) {
    final result = <CustomerShellRealtimeBinding>{};
    final branchScope = branchId?.trim();

    void add(
      String schema,
      String table,
      CustomerShellRealtimeEffect effect, {
      String? filterColumn,
      String? filterValue,
    }) {
      result.add(
        CustomerShellRealtimeBinding(
          schema: schema,
          table: table,
          effect: effect,
          filterColumn: filterColumn,
          filterValue: filterValue,
        ),
      );
    }

    void addBranchSignals() {
      add(
        'catalog',
        'customer_shell_feed_revisions',
        CustomerShellRealtimeEffect.storefront,
      );
      if (branchScope != null && branchScope.isNotEmpty) {
        add(
          'catalog',
          'customer_branch_stock_feed_revisions',
          CustomerShellRealtimeEffect.tab,
          filterColumn: 'branch_id',
          filterValue: branchScope,
        );
      }
    }

    void addCatalog({
      bool includeBundles = false,
      bool includeOptions = false,
    }) {
      add('catalog', 'products', CustomerShellRealtimeEffect.tab);
      add('catalog', 'categories', CustomerShellRealtimeEffect.tab);
      add('catalog', 'product_images', CustomerShellRealtimeEffect.tab);
      if (branchScope != null && branchScope.isNotEmpty) {
        add(
          'catalog',
          'branch_product_pricing',
          CustomerShellRealtimeEffect.tab,
          filterColumn: 'branch_id',
          filterValue: branchScope,
        );
      }
      if (includeBundles) {
        add('catalog', 'bundles', CustomerShellRealtimeEffect.tab);
        add('catalog', 'bundle_items', CustomerShellRealtimeEffect.tab);
      }
      if (includeOptions) {
        add('catalog', 'option_groups', CustomerShellRealtimeEffect.tab);
        add('catalog', 'option_values', CustomerShellRealtimeEffect.tab);
        add(
          'catalog',
          'option_group_categories',
          CustomerShellRealtimeEffect.tab,
        );
        add(
          'catalog',
          'product_option_groups',
          CustomerShellRealtimeEffect.tab,
        );
        add(
          'catalog',
          'product_option_value_pricing',
          CustomerShellRealtimeEffect.tab,
        );
      }
    }

    void addProfile() {
      final scope = userId?.trim();
      if (scope == null || scope.isEmpty) return;
      add(
        'identity',
        'profiles',
        CustomerShellRealtimeEffect.profile,
        filterColumn: 'id',
        filterValue: scope,
      );
    }

    void addLoyalty() {
      add(
        'catalog',
        'customer_loyalty_feed_revisions',
        CustomerShellRealtimeEffect.loyalty,
      );
      add('loyalty', 'loyalty_rewards', CustomerShellRealtimeEffect.loyalty);
      add('loyalty', 'loyalty_rules', CustomerShellRealtimeEffect.loyalty);
      add(
        'loyalty',
        'loyalty_tier_thresholds',
        CustomerShellRealtimeEffect.loyalty,
      );
      final scope = userId?.trim();
      if (scope == null || scope.isEmpty) return;
      add(
        'loyalty',
        'loyalty_accounts',
        CustomerShellRealtimeEffect.loyalty,
        filterColumn: 'user_id',
        filterValue: scope,
      );
      add(
        'loyalty',
        'loyalty_transactions',
        CustomerShellRealtimeEffect.loyalty,
        filterColumn: 'user_id',
        filterValue: scope,
      );
    }

    switch (tab) {
      case MainTab.home:
        addCatalog(includeBundles: true);
        add('marketing', 'banners', CustomerShellRealtimeEffect.tab);
        add('marketing', 'banner_categories', CustomerShellRealtimeEffect.tab);
        add('marketing', 'banner_products', CustomerShellRealtimeEffect.tab);
        addProfile();
        addLoyalty();
        addBranchSignals();
      case MainTab.categories:
        addCatalog();
        addBranchSignals();
      case MainTab.cart:
        addCatalog(includeBundles: true, includeOptions: true);
        addBranchSignals();
        final scope = userId?.trim();
        if (scope != null && scope.isNotEmpty) {
          add(
            'orders',
            'carts',
            CustomerShellRealtimeEffect.tab,
            filterColumn: 'user_id',
            filterValue: scope,
          );
          // These child rows have no direct user_id. Their Production RLS
          // policies resolve ownership through orders.carts for this auth.uid.
          add('orders', 'cart_items', CustomerShellRealtimeEffect.tab);
          add('orders', 'cart_item_options', CustomerShellRealtimeEffect.tab);
        }
      case MainTab.favorites:
        addCatalog();
        addBranchSignals();
        final scope = userId?.trim();
        if (scope != null && scope.isNotEmpty) {
          add(
            'engagement',
            'customer_favorites',
            CustomerShellRealtimeEffect.tab,
            filterColumn: 'user_id',
            filterValue: scope,
          );
        }
      case MainTab.settings:
        addProfile();
        final scope = userId?.trim();
        if (scope != null && scope.isNotEmpty) {
          add(
            'identity',
            'customer_addresses',
            CustomerShellRealtimeEffect.addresses,
            filterColumn: 'user_id',
            filterValue: scope,
          );
        }
    }

    return List<CustomerShellRealtimeBinding>.unmodifiable(result);
  }
}

/// Keeps one channel for the active shell tab. Events are debounced and only
/// invalidate Cubits; repository reads remain the source of truth.
class CustomerShellRealtimeFeed {
  CustomerShellRealtimeFeed({
    required this.client,
    required this.onInvalidated,
    required this.onReconnected,
    this.debounceDuration = const Duration(milliseconds: 350),
  }) {
    _authSubscription = client.auth.onAuthStateChange.listen((_) {
      final scope = _scope;
      if (scope != null) {
        unawaited(
          updateScope(
            tab: scope.tab,
            branchId: scope.branchId,
          ).catchError((Object _, StackTrace _) {}),
        );
      }
    });
  }

  final SupabaseClient client;
  final void Function(Set<CustomerShellRealtimeEffect> effects) onInvalidated;
  final VoidCallback onReconnected;
  final Duration debounceDuration;

  StreamSubscription<AuthState>? _authSubscription;
  RealtimeChannel? _channel;
  Timer? _debounce;
  Timer? _retry;
  CustomerShellRealtimeScope? _scope;
  final Set<CustomerShellRealtimeEffect> _pendingEffects = {};
  int _generation = 0;
  int _channelSequence = 0;
  int _retryAttempt = 0;
  bool _disposed = false;

  Future<void> updateScope({required MainTab tab, String? branchId}) async {
    if (_disposed) return;
    final scope = CustomerShellRealtimeScope(
      tab: tab,
      branchId: branchId,
      userId: client.auth.currentUser?.id,
    );
    final sameScope = scope == _scope;
    if (sameScope && _channel != null) return;

    _scope = scope;
    final generation = ++_generation;
    _retry?.cancel();
    _retry = null;
    if (!sameScope) _retryAttempt = 0;
    _debounce?.cancel();
    _debounce = null;
    _pendingEffects.clear();

    final oldChannel = _channel;
    _channel = null;
    if (oldChannel != null) await _removeChannel(oldChannel);
    if (_disposed || generation != _generation) return;

    final bindings = CustomerShellRealtimePlan.forTab(
      tab,
      branchId: branchId,
      userId: scope.userId,
    );
    if (bindings.isEmpty) return;

    var channel = client.channel('customer-shell-live-${_channelSequence++}');
    for (final binding in bindings) {
      final column = binding.filterColumn;
      final value = binding.filterValue;
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: binding.schema,
        table: binding.table,
        filter: column == null || value == null
            ? null
            : PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: column,
                value: value,
              ),
        callback: (_) => _queue(binding.effect, generation),
      );
    }

    _channel = channel;
    channel.subscribe((status, _) => _onStatus(channel, generation, status));
  }

  void _onStatus(
    RealtimeChannel channel,
    int generation,
    RealtimeSubscribeStatus status,
  ) {
    if (_disposed ||
        generation != _generation ||
        !identical(channel, _channel)) {
      return;
    }
    switch (status) {
      case RealtimeSubscribeStatus.subscribed:
        _retryAttempt = 0;
        // A read may have completed before this join. Reconcile after every
        // successful join so initial entry and reconnect gaps cannot go stale.
        onReconnected();
      case RealtimeSubscribeStatus.channelError:
      case RealtimeSubscribeStatus.timedOut:
      case RealtimeSubscribeStatus.closed:
        _scheduleRetry(generation);
    }
  }

  void _queue(CustomerShellRealtimeEffect effect, int generation) {
    if (_disposed || generation != _generation) return;
    _pendingEffects.add(effect);
    _debounce?.cancel();
    _debounce = Timer(debounceDuration, () {
      _debounce = null;
      if (_disposed || generation != _generation || _pendingEffects.isEmpty) {
        return;
      }
      final effects = Set<CustomerShellRealtimeEffect>.unmodifiable(
        _pendingEffects,
      );
      _pendingEffects.clear();
      onInvalidated(effects);
    });
  }

  void _scheduleRetry(int generation) {
    if (_disposed || generation != _generation || _retry != null) return;
    final seconds = 1 << _retryAttempt.clamp(0, 4);
    _retryAttempt = (_retryAttempt + 1).clamp(0, 4);
    _retry = Timer(Duration(seconds: seconds), () async {
      _retry = null;
      if (_disposed || generation != _generation) return;
      final oldChannel = _channel;
      _channel = null;
      if (oldChannel != null) await _removeChannel(oldChannel);
      if (_disposed || generation != _generation) return;
      final scope = _scope;
      if (scope != null) {
        await updateScope(tab: scope.tab, branchId: scope.branchId);
      }
    });
  }

  Future<void> _removeChannel(RealtimeChannel channel) async {
    try {
      await client.removeChannel(channel);
    } catch (_) {
      // A socket that has already closed needs no second recovery action.
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    _retry?.cancel();
    _retry = null;
    _debounce?.cancel();
    _debounce = null;
    _pendingEffects.clear();
    await _authSubscription?.cancel();
    _authSubscription = null;
    final channel = _channel;
    _channel = null;
    if (channel != null) await _removeChannel(channel);
  }
}

@immutable
class CustomerShellRealtimeScope {
  const CustomerShellRealtimeScope({
    required this.tab,
    required this.branchId,
    required this.userId,
  });

  final MainTab tab;
  final String? branchId;
  final String? userId;

  @override
  bool operator ==(Object other) =>
      other is CustomerShellRealtimeScope &&
      tab == other.tab &&
      branchId == other.branchId &&
      userId == other.userId;

  @override
  int get hashCode => Object.hash(tab, branchId, userId);
}
