import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/admin_avatar_links.dart';
import 'package:admin_app/core/error/admin_error_log.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/features/orders/domain/entities/order_status_rules.dart';
import 'package:admin_app/features/orders/domain/repositories/order_repository.dart';

class AdminOrderRepository implements OrderRepository {
  AdminOrderRepository([this._client]);

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? SupabaseService.client;

  Future<Map<String, dynamic>> previewMoyasarRefundAllocation(
    String orderId,
  ) async {
    final value = await _supabase.rpc(
      'admin_moyasar_refund_preview',
      params: {'p_order_id': orderId},
    );
    if (value is! Map) throw StateError('refund_preview:invalid_response');
    return Map<String, dynamic>.from(value);
  }

  Future<Map<String, dynamic>> requestMoyasarRefundAllocation({
    required String orderId,
    required List<Map<String, dynamic>> selections,
    required bool includeDelivery,
    required String reason,
    required String requestKey,
    required int policyVersion,
  }) async {
    final value = await _supabase.rpc(
      'admin_request_moyasar_refund_allocation',
      params: {
        'p_order_id': orderId,
        'p_selections': selections,
        'p_include_delivery': includeDelivery,
        'p_reason': reason,
        'p_request_key': requestKey,
        'p_expected_policy_version': policyVersion,
      },
    );
    if (value is! Map) throw StateError('refund_request:invalid_response');
    return Map<String, dynamic>.from(value);
  }

  Future<String> partialMoyasarRefund(
    String orderId,
    int amountMinor,
    String requestId,
  ) async {
    final response = await _supabase.functions.invoke(
      'moyasar-partial-refund',
      body: {
        'order_id': orderId,
        'amount_minor': amountMinor,
        'request_id': requestId,
      },
    );
    if (response.status < 200 ||
        response.status >= 300 ||
        response.data is! Map ||
        response.data['status'] != 'partially_refunded') {
      final errorCode = response.data is Map
          ? response.data['error']?.toString()
          : null;
      throw StateError('order_refund:${errorCode ?? 'request_failed'}');
    }
    return response.data['refund_id'].toString();
  }

  Future<String> fullMoyasarRefund(String orderId, String reason) async {
    final response = await _supabase.functions.invoke(
      'moyasar-refund-order',
      body: {'order_id': orderId, 'refund_method': 'moyasar', 'reason': reason},
    );
    if (response.status < 200 ||
        response.status >= 300 ||
        response.data is! Map ||
        response.data['status'] != 'cancelled') {
      final errorCode = response.data is Map
          ? response.data['error']?.toString()
          : null;
      throw StateError('order_refund:${errorCode ?? 'request_failed'}');
    }
    return response.data['refund_id'].toString();
  }

  Future<Map<String, dynamic>> applyMoyasarRefundEffects(
    String refundId,
  ) async {
    final value = await _supabase.rpc(
      'admin_apply_moyasar_refund_effects',
      params: {'p_refund_id': refundId},
    );
    if (value is! Map) throw StateError('refund_effects:invalid_response');
    return Map<String, dynamic>.from(value);
  }

  @override
  Future<List<AdminOrder>> loadOrders() async {
    // Pickup times are an add-on to the order list: a missing or failing
    // schedule RPC must not hide every order behind the load error.
    // Both reads are independent. Attach error handlers together so an early
    // order failure is propagated even while the optional schedule read runs.
    final results = await Future.wait<Object?>([
      _ordersWithAvatars(),
      _pickupSchedules(),
    ], eagerError: true);
    final response = results[0];
    final schedules = results[1] as Map<String, dynamic>;
    if (response is List) {
      return response
          .whereType<Map>()
          .map((row) {
            final data = Map<String, dynamic>.from(row);
            data['scheduled_pickup_at'] = schedules[data['id']?.toString()];
            return AdminOrder.fromJson(data);
          })
          .toList(growable: false);
    }
    return const <AdminOrder>[];
  }

  Future<Object?> _ordersWithAvatars() async => AdminAvatarLinks.signTree(
    await _supabase.rpc('admin_orders'),
    client: _supabase,
  );

  @override
  Future<void> updateOrderStatus(String orderId, String status) async {
    await _supabase.rpc(
      'admin_update_order_status',
      params: {'p_order_id': orderId, 'p_status': status},
    );
  }

  @override
  Future<OrderStatusRules?> loadStatusRules() async {
    final response = await _supabase.rpc('admin_order_status_matrix');
    if (response is! Map) return null;
    return OrderStatusRules.fromJson(response);
  }

  @override
  Future<void> updatePaymentStatus(String orderId, String paymentStatus) async {
    await _supabase.rpc(
      'admin_update_payment_status',
      params: {'p_order_id': orderId, 'p_payment_status': paymentStatus},
    );
  }

  @override
  Future<void> refundAndCancelOrder(String orderId, String refundMethod) async {
    final response = await _supabase.functions.invoke(
      'moyasar-refund-order',
      body: {'order_id': orderId, 'refund_method': refundMethod},
    );
    if (response.status < 200 ||
        response.status >= 300 ||
        response.data is! Map ||
        response.data['status'] != 'cancelled') {
      final errorCode = response.data is Map
          ? response.data['error']?.toString()
          : null;
      throw StateError('order_refund:${errorCode ?? 'request_failed'}');
    }
  }

  @override
  Future<void> addOrderItem(
    String orderId,
    String productId,
    int quantity,
  ) async {
    await _supabase.rpc(
      'admin_add_order_item',
      params: {
        'p_order_id': orderId,
        'p_product_id': productId,
        'p_quantity': quantity,
      },
    );
  }

  Future<Map<String, dynamic>> _pickupSchedules() async {
    try {
      final response = await _supabase.rpc('admin_order_pickup_schedules');
      return response is Map
          ? Map<String, dynamic>.from(response)
          : const <String, dynamic>{};
    } catch (error) {
      logAdminError(operation: 'admin.orders.pickup_schedules', error: error);
      return const <String, dynamic>{};
    }
  }

  @override
  Future<void> removeOrderItem(String orderItemId) async {
    await _supabase.rpc(
      'admin_remove_order_item',
      params: {'p_order_item_id': orderItemId},
    );
  }

  @override
  Future<void> markOrderViewed(String orderId) async {
    await _supabase.rpc(
      'admin_mark_order_viewed',
      params: {'p_order_id': orderId},
    );
  }
}
