import 'dart:convert';

import 'package:new_coffee/core/constant/app_constant.dart';
import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/loyalty/data/model/loyalty_transaction.dart';
import 'package:new_coffee/features/loyalty/data/model/loyalty_tier_threshold.dart';
import 'package:new_coffee/features/loyalty/data/model/reward_model.dart';
import 'package:new_coffee/features/menu/data/repositories/batch_product_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Earn rules in the order `place_order()` picks them: active rules not past
/// `valid_to`, newest `valid_from` first. The first entry earns the points.
List<LoyaltyRule> _earnRulesFrom(List<Map<String, dynamic>> rows) {
  final now = DateTime.now();
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  final rules = [for (final row in rows) LoyaltyRule.fromDatabase(row)]
      .where((rule) => rule.isEffectiveAt(now))
      .toList();
  rules.sort((a, b) => (b.validFrom ?? epoch).compareTo(a.validFrom ?? epoch));
  return rules;
}

/// Public loyalty catalogue: earn rules, redeemable rewards and currency.
class LoyaltyCatalog {
  const LoyaltyCatalog({
    this.rules = const [],
    this.rewards = const [],
    this.tiers = const [],
    this.currencyCode = AppConstant.defaultCurrencyCode,
  });

  final List<LoyaltyRule> rules;
  final List<RewardModel> rewards;
  final List<LoyaltyTierThreshold> tiers;
  final String currencyCode;

  /// Active rule with the latest validity wins, matching `place_order()`.
  /// `rules` is already filtered and ordered that way.
  LoyaltyRule? get activeRule => rules.isEmpty ? null : rules.first;
}

/// Server-owned wallet. Null means guest/offline mode, not zero points.
class LoyaltyWallet {
  const LoyaltyWallet({
    required this.balance,
    this.lifetimePoints = 0,
    this.tier = 'bronze',
    this.transactions = const [],
    this.hasMoreTransactions = false,
  });

  final int balance;
  final int lifetimePoints;
  final String tier;
  final List<LoyaltyTransaction> transactions;
  final bool hasMoreTransactions;
}

/// Reads loyalty reference data and, when signed in, the customer's ledger.
///
/// Guest mode intentionally keeps a device wallet: loyalty has no meaning
/// without an account on the server, but the demo checkout also has no real
/// order placement yet. Server balances are never merged with device points.
abstract class LoyaltyRepository {
  Future<LoyaltyCatalog> loadCatalog();
  Future<LoyaltyWallet?> loadWallet();

  /// Spends points on [rewardId] and returns the new balance.
  ///
  /// [branchId] is required for product and bundle rewards (the server creates
  /// a free pickup order there and deducts stock) and is ignored for plan
  /// rewards.
  Future<int> redeemReward({required String rewardId, String? branchId});
}

/// Optional paged history reader for account wallets.
abstract interface class LoyaltyTransactionHistoryRepository {
  Future<List<LoyaltyTransaction>> loadTransactions({
    required int offset,
    int limit = 50,
  });
}

class LoyaltyRepositoryImpl
    implements LoyaltyRepository, LoyaltyTransactionHistoryRepository {
  const LoyaltyRepositoryImpl({required this._catalog, SupabaseClient? client})
    : _clientOverride = client;

  final CatalogRepository _catalog;
  final SupabaseClient? _clientOverride;

  SupabaseClient? get _client =>
      _clientOverride ??
      (SupabaseService.isReady ? SupabaseService.client : null);

  User? get _user => _client?.auth.currentUser;

  @override
  Future<LoyaltyCatalog> loadCatalog() async {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Loyalty catalogue needs a configured Supabase backend.',
      );
    }

    final results = await Future.wait([
      client.from('loyalty_rules').select().eq('is_active', true),
      client
          .from('loyalty_rewards')
          .select()
          .eq('is_active', true)
          .order('points_cost', ascending: true),
      client.from('brand').select('currency_code').limit(1),
      client.from('loyalty_tier_thresholds').select().order('sort_order'),
    ]);
    final ruleRows = (results[0] as List).cast<Map<String, dynamic>>();
    final rewardRows = (results[1] as List).cast<Map<String, dynamic>>();
    final brandRows = (results[2] as List).cast<Map<String, dynamic>>();
    final tierRows = (results[3] as List).cast<Map<String, dynamic>>();

    final productIds = rewardRows
        .where(
          (row) =>
              RewardTargetType.fromWire(row['reward_type']) ==
              RewardTargetType.product,
        )
        .map((row) => row['product_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    final productsById = {
      for (final product in await getProductsByIds(_catalog, productIds))
        product.id: product,
    };
    final rewards = <RewardModel>[];
    for (final row in rewardRows) {
      final type = RewardTargetType.fromWire(row['reward_type']);
      final product = type.isProduct
          ? productsById[row['product_id']?.toString()]
          : null;
      // A product reward without a readable product has nothing to deliver, so
      // it is skipped. Bundles and plans are delivered by id.
      if (type.isProduct && product == null) continue;
      rewards.add(RewardModel.fromDatabase(row: row, product: product));
    }

    return LoyaltyCatalog(
      rules: _earnRulesFrom(ruleRows),
      rewards: rewards,
      tiers: [
        for (final row in tierRows) LoyaltyTierThreshold.fromDatabase(row),
      ],
      currencyCode: brandRows.isEmpty
          ? AppConstant.defaultCurrencyCode
          : Db.text(
              brandRows.first['currency_code'],
              AppConstant.defaultCurrencyCode,
            ),
    );
  }

  @override
  Future<LoyaltyWallet?> loadWallet() async {
    final user = _user;
    final client = _client;
    if (user == null || client == null) return null;

    final results = await Future.wait([
      client.from('user_points').select().eq('user_id', user.id).maybeSingle(),
      client
          .from('loyalty_transactions')
          .select('id, points, reason, note, balance_after, created_at')
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(51),
    ]);
    final account = results[0] as Map<String, dynamic>?;
    final allTransactionRows = (results[1] as List)
        .cast<Map<String, dynamic>>();
    final hasMoreTransactions = allTransactionRows.length > 50;
    final transactionRows = allTransactionRows.take(50);

    return LoyaltyWallet(
      balance: Db.asInt(account?['points_balance']),
      lifetimePoints: Db.asInt(account?['lifetime_points']),
      tier: Db.text(account?['tier'], 'bronze'),
      hasMoreTransactions: hasMoreTransactions,
      transactions: [
        for (final row in transactionRows) LoyaltyTransaction.fromDatabase(row),
      ],
    );
  }

  @override
  Future<List<LoyaltyTransaction>> loadTransactions({
    required int offset,
    int limit = 50,
  }) async {
    final client = _client;
    final user = _user;
    if (client == null || user == null) return const [];
    final safeOffset = offset.clamp(0, 1000000);
    final safeLimit = limit.clamp(1, 200);
    final rows = await client
        .from('loyalty_transactions')
        .select('id, points, reason, note, balance_after, created_at')
        .eq('user_id', user.id)
        .order('created_at', ascending: false)
        .range(safeOffset, safeOffset + safeLimit - 1);
    return [
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        LoyaltyTransaction.fromDatabase(row),
    ];
  }

  @override
  Future<int> redeemReward({required String rewardId, String? branchId}) async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Sign in before redeeming a server reward.');
    }
    final branch = branchId?.trim() ?? '';
    final balance = await client.rpc(
      'redeem_loyalty_reward',
      params: {
        'p_reward_id': rewardId,
        // The server requires a branch for product/bundle rewards and ignores
        // it for plan rewards, so an account-wide plan may omit it.
        'p_branch_id': branch.isEmpty ? null : branch,
      },
    );
    return Db.asInt(balance);
  }
}

/// Device wallet for guests. Starts empty: points are only ever recorded from
/// real guest checkouts, never granted as a fabricated welcome bonus.
class GuestLoyaltyWalletStore {
  const GuestLoyaltyWalletStore();

  static const storageKey = 'loyalty_wallet_v1';
  static const maxHistory = 50;

  Future<({int balance, List<LoyaltyTransaction> transactions})> load() async {
    try {
      final raw = await SharedPref.getValue(key: storageKey);
      if (raw == null || raw.isEmpty) {
        return (balance: 0, transactions: <LoyaltyTransaction>[]);
      }
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return (
        balance: (json['balance'] as num?)?.toInt() ?? 0,
        transactions:
            (json['transactions'] as List?)
                ?.map(LoyaltyTransaction.fromJson)
                .whereType<LoyaltyTransaction>()
                .toList() ??
            [],
      );
    } catch (_) {
      return (balance: 0, transactions: <LoyaltyTransaction>[]);
    }
  }

  Future<void> save({
    required int balance,
    required List<LoyaltyTransaction> transactions,
  }) async {
    try {
      await SharedPref.setValue(
        key: storageKey,
        value: jsonEncode({
          'balance': balance,
          'transactions': [
            for (final item in transactions.take(maxHistory)) item.toJson(),
          ],
        }),
      );
    } catch (_) {
      // Best-effort: never break checkout if storage fails.
    }
  }
}
