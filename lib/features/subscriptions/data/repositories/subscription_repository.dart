import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_qr_preview.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan_product.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_usage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class SubscriptionRepository {
  Future<List<SubscriptionPlan>> plans({String? branchId});
  Future<List<SubscriptionPlanProduct>> planProducts(String planId);
  Future<CustomerSubscription?> mySubscription();
  Future<List<CustomerSubscription>> mySubscriptions();

  Future<CustomerSubscription> subscribe({
    required String planId,
    required String branchId,
    required String idempotencyKey,
    required bool autoRenew,
  });
  Future<int> reserveForOrder({
    required String orderId,
    required String subscriptionId,
    required String branchId,
    required List<Map<String, dynamic>> lines,
    required String idempotencyKey,
  });
  Future<CustomerSubscription> renew({
    required String subscriptionId,
    required String branchId,
    required String paymentReference,
    required String idempotencyKey,
  });
  Future<CustomerSubscription> changePlan({
    required String subscriptionId,
    required String planId,
    required String branchId,
    required String eventKind,
    required String idempotencyKey,
  }) => throw UnimplementedError('changePlan is not implemented');
  Future<Map<String, dynamic>> paymentQuote({required String subscriptionId}) =>
      throw UnimplementedError('paymentQuote is not implemented');
  Future<void> setInvoiceBuyer({
    required String subscriptionId,
    required Map<String, dynamic>? buyer,
  }) => throw UnimplementedError('setInvoiceBuyer is not implemented');
  Future<void> setAutoRenew({
    required String subscriptionId,
    required bool enabled,
  });
  Future<void> cancel({required String subscriptionId});
  Future<List<SubscriptionUsage>> usageHistory({String? subscriptionId});
  Future<String> generateQrToken({required String subscriptionId});
  Future<int> consumeQr({
    required String token,
    required String branchId,
    required String productId,
    int quantity = 1,
    required String idempotencyKey,
  });

  /// Read-only verification of a subscription QR token for the cashier.
  ///
  /// Concrete on the interface so existing implementations and test doubles
  /// keep compiling; only [SubscriptionRepositoryImpl] calls the server.
  /// The default throws, because silently pretending to verify a token the
  /// backend never checked would be worse than failing loudly.
  Future<SubscriptionQrPreview> previewQr({
    required String token,
    required String branchId,
  }) => throw UnimplementedError('previewQr is not implemented');

  /// The 8-digit numbers belonging to a just-minted QR token.
  ///
  /// Concrete on the interface for the same reason as [previewQr]: the
  /// customer can still show the QR when the numbers cannot be read, so the
  /// default is "unavailable", never a fabricated code.
  Future<String?> qrNumericCode(String token) async => null;
}

/// Optional fiscal archive access for a customer's own subscription invoices.
/// Implementations use the owner-scoped RPC and the same private document
/// endpoint as order invoices.
abstract interface class SubscriptionFiscalInvoiceDelivery {
  Future<List<Map<String, dynamic>>> fiscalInvoices(String subscriptionId);

  Future<Map<String, dynamic>?> fiscalDocument(
    String documentId, {
    required bool adjustment,
    required String intent,
    required String artifact,
  });
}

class SubscriptionRepositoryImpl
    implements SubscriptionRepository, SubscriptionFiscalInvoiceDelivery {
  SubscriptionRepositoryImpl({SupabaseClient? client})
    : _clientOverride = client;

  final SupabaseClient? _clientOverride;

  SupabaseClient? get _client =>
      _clientOverride ??
      (SupabaseService.isReady ? SupabaseService.client : null);

  @override
  Future<List<SubscriptionPlan>> plans({String? branchId}) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    final rows = await client.rpc(
      'list_subscription_plans',
      params: {
        if (branchId != null && branchId.isNotEmpty) 'p_branch_id': branchId,
      },
    );
    if (rows is! List) return const [];
    return [
      for (final row in rows)
        if (row is Map<String, dynamic>) SubscriptionPlan.fromDatabase(row),
    ];
  }

  @override
  Future<List<SubscriptionPlanProduct>> planProducts(String planId) async {
    final client = _client;
    if (client == null) return const [];
    final rows = await client.rpc(
      'subscription_plan_products',
      params: {'p_plan_id': planId},
    );
    if (rows is! List) return const [];
    final products = [
      for (final row in rows)
        if (row is Map<String, dynamic>)
          SubscriptionPlanProduct.fromDatabase(row),
    ];
    final hasQuantity = rows.any(
      (row) => row is Map<String, dynamic> && row.containsKey('quantity'),
    );
    if (hasQuantity || products.isEmpty) return products;
    try {
      final qtyRows = await client
          .schema('subscriptions')
          .from('plan_products')
          .select('product_id, quantity')
          .eq('plan_id', planId);
      final quantities = <String, int>{};
      for (final row in qtyRows) {
        final id = Db.text(row['product_id']);
        if (id.isNotEmpty) {
          quantities[id] = Db.asInt(row['quantity'], fallback: 1);
        }
      }
      if (quantities.isEmpty) return products;
      return [
        for (final product in products)
          if (quantities.containsKey(product.id))
            product.copyWith(quantity: quantities[product.id])
          else
            product,
      ];
    } catch (_) {
      return products;
    }
  }

  @override
  Future<CustomerSubscription?> mySubscription() async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) return null;
    final rows = await client.rpc('my_subscription');
    if (rows is! List || rows.isEmpty || rows.first is! Map<String, dynamic>) {
      return null;
    }
    return CustomerSubscription.fromDatabase(
      rows.first as Map<String, dynamic>,
    );
  }

  @override
  Future<List<CustomerSubscription>> mySubscriptions() async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) return const [];
    final rows = await client.rpc('list_my_subscriptions');
    if (rows is! List) return const [];
    return [
      for (final row in rows)
        if (row is Map<String, dynamic>) CustomerSubscription.fromDatabase(row),
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> fiscalInvoices(
    String subscriptionId,
  ) async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) {
      return const [];
    }
    final rows = await client.rpc(
      'my_subscription_invoices',
      params: {'p_subscription_id': subscriptionId},
    );
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  @override
  Future<Map<String, dynamic>?> fiscalDocument(
    String documentId, {
    required bool adjustment,
    required String intent,
    required String artifact,
  }) async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) return null;
    if (!const {'view', 'download', 'share', 'print'}.contains(intent) ||
        !const {'pdfa3', 'xml', 'pdfa3_xml'}.contains(artifact)) {
      throw ArgumentError('Unsupported fiscal document action.');
    }
    final response = await client.functions.invoke(
      'invoice-documents',
      body: {
        if (adjustment)
          'adjustment_id': documentId
        else
          'invoice_id': documentId,
        'intent': intent,
        'artifact': artifact,
      },
    );
    if (response.data is! Map) return null;
    final result = Map<String, dynamic>.from(response.data as Map);
    final project = Uri.tryParse(AppConfig.supabaseUrl);
    for (final key in const ['signed_url', 'xml_signed_url']) {
      final raw = result[key]?.toString();
      if (raw == null || raw.isEmpty) continue;
      final uri = Uri.tryParse(raw);
      if (uri == null ||
          project == null ||
          uri.scheme != 'https' ||
          uri.host != project.host) {
        result.remove(key);
      }
    }
    return result;
  }

  @override
  Future<CustomerSubscription> subscribe({
    required String planId,
    required String branchId,
    required String idempotencyKey,
    required bool autoRenew,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    final createdId = await client.rpc<String>(
      'begin_subscription_fiscal_cycle',
      params: {
        'p_plan_id': planId,
        'p_branch_id': branchId,
        'p_event_kind': 'initial_purchase',
        'p_source_subscription_id': null,
        'p_idempotency_key': idempotencyKey,
        'p_auto_renew': autoRenew,
      },
    );
    final subscription = (await mySubscriptions())
        .where((item) => item.id == createdId)
        .firstOrNull;
    if (subscription == null) throw StateError('Subscription was not created.');
    return subscription;
  }

  @override
  Future<int> reserveForOrder({
    required String orderId,
    required String subscriptionId,
    required String branchId,
    required List<Map<String, dynamic>> lines,
    required String idempotencyKey,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    final result = await client.rpc(
      'reserve_subscription_for_order',
      params: {
        'p_order_id': orderId,
        'p_subscription_id': subscriptionId,
        'p_branch_id': branchId,
        'p_lines': lines,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return Db.asInt(result);
  }

  @override
  Future<CustomerSubscription> renew({
    required String subscriptionId,
    required String branchId,
    required String paymentReference,
    required String idempotencyKey,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    final current = (await mySubscriptions())
        .where((item) => item.id == subscriptionId)
        .firstOrNull;
    if (current == null) throw StateError('Subscription not found.');
    final renewedId = await client.rpc<String>(
      'begin_subscription_fiscal_cycle',
      params: {
        'p_plan_id': current.planId,
        'p_branch_id': branchId,
        'p_event_kind': 'renewal',
        'p_source_subscription_id': subscriptionId,
        'p_idempotency_key': idempotencyKey,
      },
    );
    final subscription = (await mySubscriptions())
        .where((item) => item.id == renewedId)
        .firstOrNull;
    if (subscription == null) throw StateError('Subscription was not renewed.');
    return subscription;
  }

  @override
  Future<CustomerSubscription> changePlan({
    required String subscriptionId,
    required String planId,
    required String branchId,
    required String eventKind,
    required String idempotencyKey,
  }) async {
    if (eventKind != 'upgrade' && eventKind != 'downgrade') {
      throw ArgumentError.value(eventKind, 'eventKind');
    }
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    final createdId = await client.rpc<String>(
      'begin_subscription_fiscal_cycle',
      params: {
        'p_plan_id': planId,
        'p_branch_id': branchId,
        'p_event_kind': eventKind,
        'p_source_subscription_id': subscriptionId,
        'p_idempotency_key': idempotencyKey,
      },
    );
    final created = (await mySubscriptions())
        .where((item) => item.id == createdId)
        .firstOrNull;
    if (created == null) {
      throw StateError('Subscription cycle was not created.');
    }
    return created;
  }

  @override
  Future<Map<String, dynamic>> paymentQuote({
    required String subscriptionId,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    final result = await client.rpc(
      'subscription_payment_quote',
      params: {'p_subscription_id': subscriptionId},
    );
    if (result is! Map<String, dynamic>) {
      throw StateError('Subscription quote is unavailable.');
    }
    return result;
  }

  @override
  Future<void> setInvoiceBuyer({
    required String subscriptionId,
    required Map<String, dynamic>? buyer,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    await client.rpc(
      'set_subscription_invoice_buyer',
      params: {'p_subscription_id': subscriptionId, 'p_buyer': buyer},
    );
  }

  @override
  Future<void> setAutoRenew({
    required String subscriptionId,
    required bool enabled,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    await client.rpc(
      'set_subscription_auto_renew',
      params: {'p_subscription_id': subscriptionId, 'p_enabled': enabled},
    );
  }

  @override
  Future<void> cancel({required String subscriptionId}) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    await client.rpc(
      'cancel_subscription',
      params: {'p_subscription_id': subscriptionId},
    );
  }

  @override
  Future<List<SubscriptionUsage>> usageHistory({String? subscriptionId}) async {
    final client = _client;
    if (client == null) return const [];
    final rows = await client.rpc(
      'subscription_usage_history',
      params: {
        if (subscriptionId != null && subscriptionId.isNotEmpty)
          'p_subscription_id': subscriptionId,
      },
    );
    if (rows is! List) return const [];
    return [
      for (final row in rows)
        if (row is Map<String, dynamic>) SubscriptionUsage.fromDatabase(row),
    ];
  }

  @override
  Future<String> generateQrToken({required String subscriptionId}) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    final result = await client.rpc(
      'generate_subscription_qr',
      params: {'p_subscription_id': subscriptionId},
    );
    return result.toString();
  }

  @override
  Future<String?> qrNumericCode(String token) async {
    final client = _client;
    if (client == null) return null;
    final result = await client.rpc(
      'subscription_qr_numeric_code',
      params: {'p_token': token.trim()},
    );
    final code = result?.toString().trim() ?? '';
    return code.isEmpty ? null : code;
  }

  @override
  Future<int> consumeQr({
    required String token,
    required String branchId,
    required String productId,
    int quantity = 1,
    required String idempotencyKey,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    final result = await client.rpc(
      'consume_subscription_qr',
      params: {
        // The cashier may type the collection numbers instead of scanning:
        // group separators typed between digits never reach the server.
        'p_token': token.replaceAll(RegExp(r'[\s-]'), ''),
        'p_branch_id': branchId,
        'p_product_id': productId,
        'p_quantity': quantity,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return Db.asInt(result);
  }

  @override
  Future<SubscriptionQrPreview> previewQr({
    required String token,
    required String branchId,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Subscriptions need a configured Supabase backend.');
    }
    final rows = await client.rpc(
      'preview_subscription_qr',
      params: {
        'p_token': token.replaceAll(RegExp(r'[\s-]'), ''),
        'p_branch_id': branchId,
      },
    );
    if (rows is! List || rows.isEmpty || rows.first is! Map<String, dynamic>) {
      throw StateError('Subscription QR was not verified.');
    }
    return SubscriptionQrPreview.fromDatabase(
      rows.first as Map<String, dynamic>,
    );
  }
}
