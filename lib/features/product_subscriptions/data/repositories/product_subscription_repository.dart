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

  Future<void> update(Map<String, dynamic> payload) async {
    await _db.rpc(
      'update_my_customer_product_subscription',
      params: {'p_payload': payload},
    );
  }

  Future<List<Map<String, dynamic>>> catalog(String branchId) async {
    final response = await _db.rpc(
      'customer_recurring_product_catalog',
      params: {'p_branch_id': branchId},
    );
    return (response as List? ?? const [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> quote({
    required String branchId,
    required List<Map<String, dynamic>> items,
    required String fulfillmentType,
    String? addressId,
  }) async {
    final response = await _db.rpc(
      'quote_customer_product_order',
      params: {
        'p_branch_id': branchId,
        'p_lines': items,
        'p_fulfillment_type': fulfillmentType,
        'p_address_id': addressId,
      },
    );
    if (response is! Map) throw StateError('Price estimate unavailable');
    return Map<String, dynamic>.from(response);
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
