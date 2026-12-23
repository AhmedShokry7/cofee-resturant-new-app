import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';

abstract interface class ProductSubscriptionReader {
  Future<List<ProductSubscription>> listMine();
}

class ProductSubscriptionRepository implements ProductSubscriptionReader {
  ProductSubscriptionRepository({SupabaseClient? client})
    : _client =
          client ?? (SupabaseService.isReady ? SupabaseService.client : null);

  static const _requestTimeout = Duration(seconds: 15);

  final SupabaseClient? _client;
  SupabaseClient get _db {
    final c = _client;
    if (c == null) throw StateError('Supabase unavailable');
    return c;
  }

  @override
  Future<List<ProductSubscription>> listMine() async {
    final res = await _db
        .rpc('list_my_customer_product_subscriptions')
        .timeout(_requestTimeout);
    final list = (res as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((e) => ProductSubscription.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> create(
    Map<String, dynamic> payload, {
    required String idempotencyKey,
  }) async {
    await _db.rpc(
      'create_customer_product_subscription',
      params: {
        'p_payload': {...payload, 'idempotency_key': idempotencyKey},
      },
    );
  }

  Future<void> pause(String id) async =>
      _db.rpc('pause_my_customer_product_subscription', params: {'p_id': id});
  Future<void> resume(String id) async =>
      _db.rpc('resume_my_customer_product_subscription', params: {'p_id': id});
  Future<void> cancel(String id) async =>
      _db.rpc('cancel_my_customer_product_subscription', params: {'p_id': id});

  Future<bool> skipRun(String runId) async {
    final result = await _db.rpc(
      'skip_my_customer_product_subscription_run',
      params: {'p_run_id': runId},
    );
    return result == true;
  }
}
