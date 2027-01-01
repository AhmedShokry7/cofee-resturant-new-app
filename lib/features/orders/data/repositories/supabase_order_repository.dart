import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/services/supabase_read_service.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/observability/safe_diagnostics.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/shared/utils/rate_limit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads the caller's orders through the `public` bridge and delegates the
/// money-carrying writes to ownership-checking server RPCs.
///
/// The review write is the one customer row placed directly: the server owns the
/// only rule it has to enforce (the row must belong to `auth.uid()`), and that
/// rule is an insert policy on the table, so there is nothing for an RPC to add.
class SupabaseOrdersRepository
    implements
        OrdersRepository,
        OrderLinesRepository,
        OrderInvoiceRepository,
        CheckoutQuoteRepository,
        ReviewRepository {
  SupabaseOrdersRepository({
    SupabaseClient? client,
    Future<dynamic> Function(String name, Map<String, dynamic> params)? rpc,
    this.userIdProvider,
  }) : _client = client ?? SupabaseService.client,
       _rpcOverride = rpc;

  static const Duration _rpcTimeout = Duration(seconds: 20);

  final SupabaseClient _client;
  final Future<dynamic> Function(String name, Map<String, dynamic> params)?
  _rpcOverride;
  final String? Function()? userIdProvider;

  SupabaseClient get _readClient => SupabaseReadService.read;

  Future<dynamic> _rpc(String name, Map<String, dynamic> params) {
    final override = _rpcOverride;
    return (override == null
            ? _client.rpc(name, params: params)
            : override(name, params))
        .timeout(_rpcTimeout)
        .catchError((Object error) {
          if (error is PostgrestException) {
            SafeDiagnostics.recordBackendRpcFailure(
              rpcName: name,
              httpStatus: null,
              sqlState: error.code,
              message: error.message,
              requestId: null,
            );
          }
          throw error;
        });
  }

  /// Returned history comfortably covers years of use without paging the UI.
  static const int _defaultLimit = 100;

  String _requireUserId() {
    final userId = userIdProvider?.call() ?? _client.auth.currentUser?.id;
    if (userId == null) throw const OrderSignInRequiredException();
    return userId;
  }

  @override
  Future<List<OrderItemModel>> listOrders({
    OrderStatus? status,
    int limit = _defaultLimit,
  }) async {
    final userId = _requireUserId();
    final safeLimit = limit.clamp(1, 500);

    var query = _client.from('orders').select().eq('user_id', userId);
    if (status != null) {
      query = query.inFilter('status', OrderStatus.databaseValues(status));
    }
    final orderRows = List<Map<String, dynamic>>.from(
      await query.order('placed_at', ascending: false).limit(safeLimit) as List,
    );
    if (orderRows.isEmpty) return const [];

    final orderIds = <String>{
      for (final row in orderRows)
        if ((row['id']?.toString() ?? '').isNotEmpty) row['id'].toString(),
    }.toList();
    if (orderIds.isEmpty) return const [];

    final itemRows = List<Map<String, dynamic>>.from(
      await _readClient
              .from('order_items')
              .select()
              .inFilter('order_id', orderIds)
              .order('created_at')
          as List,
    );

    final ordersById = {for (final row in orderRows) row['id'].toString(): row};
    final itemIds = itemRows.map((row) => row['id'].toString()).toList();
    final optionsByItem = <String, List<String>>{};
    if (itemIds.isNotEmpty) {
      final options = await _readClient
          .from('order_item_options')
          .select('order_item_id,option_value_id')
          .inFilter('order_item_id', itemIds);
      for (final option in options as List) {
        final row = Map<String, dynamic>.from(option as Map);
        final id = row['option_value_id']?.toString();
        if (id != null && id.isNotEmpty) {
          (optionsByItem[row['order_item_id'].toString()] ??= []).add(id);
        }
      }
    }
    final orderPosition = {
      for (var i = 0; i < orderRows.length; i++)
        orderRows[i]['id'].toString(): i,
    };
    final lines = <OrderItemModel>[
      for (final item in itemRows)
        if (ordersById.containsKey(item['order_id']?.toString()))
          OrderItemModel.fromDatabase(
            order: ordersById[item['order_id'].toString()]!,
            item: item,
            optionValueIds: optionsByItem[item['id'].toString()] ?? const [],
          ),
    ];

    // Keep headers in recency order and lines in creation order within a
    // header. The two queries are separate because an embedded PostgREST join
    // is an unnecessary failure point for a straight parent/child read.
    lines.sort((a, b) {
      final orderCompare = (orderPosition[a.orderId] ?? 0).compareTo(
        orderPosition[b.orderId] ?? 0,
      );
      if (orderCompare != 0) return orderCompare;
      final aCreated = a.createdAt?.microsecondsSinceEpoch ?? 0;
      final bCreated = b.createdAt?.microsecondsSinceEpoch ?? 0;
      return aCreated.compareTo(bCreated);
    });
    return lines;
  }

  /// One order's lines, read by id instead of searched for in a window.
  ///
  /// The same two-step read as [listOrders] on the same bridge, because an
  /// embedded join is an unnecessary failure point here too: the owner-scoped
  /// header first, then its frozen lines in creation order.
  @override
  Future<List<OrderItemModel>> orderLines(String orderId) async {
    final userId = _requireUserId();
    // A wild string against a uuid column is a 22P02 error, so an id that is
    // not one is an order that does not exist as far as this customer goes.
    final id = Db.uuidOrNull(orderId);
    if (id == null) return const [];

    final orderRows = List<Map<String, dynamic>>.from(
      await _client
              .from('orders')
              .select()
              .eq('user_id', userId)
              .eq('id', id)
              .limit(1)
          as List,
    );
    if (orderRows.isEmpty) return const [];
    final order = orderRows.first;

    final itemRows = List<Map<String, dynamic>>.from(
      await _readClient
              .from('order_items')
              .select()
              .eq('order_id', id)
              .order('created_at')
          as List,
    );
    return [
      for (final item in itemRows)
        OrderItemModel.fromDatabase(order: order, item: Db.asMap(item)),
    ];
  }

  @override
  Future<OrderInvoice?> invoiceForOrder(
    String orderId, {
    String intent = 'view',
    String artifact = 'pdfa3_xml',
  }) async {
    if (!const {'view', 'download', 'share', 'print'}.contains(intent)) {
      throw ArgumentError.value(intent, 'intent', 'Unsupported invoice action');
    }
    if (!const {'pdfa3', 'xml', 'pdfa3_xml'}.contains(artifact)) {
      throw ArgumentError.value(
        artifact,
        'artifact',
        'Unsupported invoice artifact',
      );
    }
    _requireUserId();
    final id = Db.uuidOrNull(orderId);
    if (id == null) return null;

    final response = await _rpc('my_order_invoice', <String, dynamic>{
      'p_order_id': id,
    });
    if (response == null) return null;
    Map<String, dynamic>? invoiceJson;
    if (response is List) {
      if (response.isEmpty || response.first is! Map) return null;
      invoiceJson = Map<String, dynamic>.from(response.first as Map);
    } else if (response is Map) {
      invoiceJson = Map<String, dynamic>.from(response);
    }
    if (invoiceJson == null) return null;
    // Do not cache or persist signed URLs. The Edge Function re-checks
    // ownership and issues a fresh five-minute URL for each invoice view.
    final invoiceId = invoiceJson['invoice_id']?.toString() ?? '';
    if (invoiceId.isNotEmpty &&
        invoiceJson['status'] == 'issued' &&
        _rpcOverride == null) {
      try {
        final document = await _client.functions.invoke(
          'invoice-documents',
          body: {
            'invoice_id': invoiceId,
            'intent': intent,
            'artifact': artifact,
          },
        );
        if (document.data is Map && document.data['status'] == 'ready') {
          final signed = Uri.tryParse(
            document.data['signed_url']?.toString() ?? '',
          );
          final project = Uri.tryParse(AppConfig.supabaseUrl);
          if (signed != null &&
              project != null &&
              signed.scheme == 'https' &&
              signed.host == project.host) {
            invoiceJson['document_url'] = signed.toString();
          }
          final signedXml = Uri.tryParse(
            document.data['xml_signed_url']?.toString() ?? '',
          );
          if (signedXml != null &&
              project != null &&
              signedXml.scheme == 'https' &&
              signedXml.host == project.host) {
            invoiceJson['xml_document_url'] = signedXml.toString();
          }
        }
        if (document.data is Map) {
          invoiceJson['document_status'] = document.data['status'];
          final delivery = document.data['delivery'];
          if (delivery is Map) {
            final history = document.data['history'];
            invoiceJson['delivery_history'] = history is List
                ? history
                : [Map<String, dynamic>.from(delivery)];
          }
        }
      } catch (_) {
        // An unavailable PDF must not hide the issued invoice or receipt.
        try {
          final latest = await _rpc('my_order_invoice', <String, dynamic>{
            'p_order_id': id,
          });
          final latestJson = latest is Map
              ? Map<String, dynamic>.from(latest)
              : latest is List && latest.isNotEmpty && latest.first is Map
              ? Map<String, dynamic>.from(latest.first as Map)
              : null;
          if (latestJson != null) {
            invoiceJson['document_status'] =
                latestJson['document_status'] ?? invoiceJson['document_status'];
          }
        } catch (_) {
          // Keep the last known document state if the status read also fails.
        }
      }
    }
    return OrderInvoice.fromJson(invoiceJson);
  }

  @override
  Future<OrderInvoiceAdjustment?> invoiceAdjustmentDocument(
    OrderInvoiceAdjustment adjustment, {
    String intent = 'view',
    String artifact = 'pdfa3_xml',
  }) async {
    _requireUserId();
    if (adjustment.adjustmentId.isEmpty ||
        !const {'view', 'download', 'share', 'print'}.contains(intent) ||
        !const {'pdfa3', 'xml', 'pdfa3_xml'}.contains(artifact)) {
      return null;
    }
    final response = await _client.functions.invoke(
      'invoice-documents',
      body: {
        'adjustment_id': adjustment.adjustmentId,
        'intent': intent,
        'artifact': artifact,
      },
    );
    if (response.data is! Map) return null;
    final data = Map<String, dynamic>.from(response.data as Map);
    final project = Uri.tryParse(AppConfig.supabaseUrl);
    Uri? trustedUrl(String key) {
      final uri = Uri.tryParse(data[key]?.toString() ?? '');
      if (uri == null ||
          project == null ||
          uri.scheme != 'https' ||
          uri.host != project.host) {
        return null;
      }
      return uri;
    }

    final signed = trustedUrl('signed_url');
    final signedXml = trustedUrl('xml_signed_url');
    final rawHistory = data['history'];
    final history = (rawHistory is List ? rawHistory : const <dynamic>[])
        .whereType<Map>()
        .map((event) => Map<String, dynamic>.from(event))
        .toList(growable: false);
    return adjustment.withDocument(
      documentStatus: data['status']?.toString() ?? adjustment.documentStatus,
      documentUrl: signed?.toString(),
      xmlDocumentUrl: signedXml?.toString(),
      deliveryHistory: history,
    );
  }

  @override
  Future<PlacedOrder> placeOrder({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String idempotencyKey,
    String fulfillmentType = 'pickup',
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    String? note,
  }) => Future.error(
    StateError(
      'Checkout quote and cart revision are required to place an order.',
    ),
  );

  @override
  Future<PlacedOrder> placeOrderWithQuote({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String idempotencyKey,
    required double expectedTotal,
    String fulfillmentType = 'pickup',
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    String? note,
    String? subscriptionRunId,
    DateTime? scheduledPickupAt,
    required int expectedCartRevision,
    required String paymentMethodCode,
  }) => _submitOrder(
    branchId: branchId,
    lines: lines,
    idempotencyKey: idempotencyKey,
    fulfillmentType: fulfillmentType,
    deliveryZoneId: deliveryZoneId,
    addressId: addressId,
    couponCode: couponCode,
    note: note,
    expectedTotal: expectedTotal,
    subscriptionRunId: subscriptionRunId,
    scheduledPickupAt: scheduledPickupAt,
    expectedCartRevision: expectedCartRevision,
    paymentMethodCode: paymentMethodCode,
  );

  Future<PlacedOrder> _submitOrder({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String idempotencyKey,
    String fulfillmentType = 'pickup',
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    String? note,
    double? expectedTotal,
    String? subscriptionRunId,
    DateTime? scheduledPickupAt,
    required int expectedCartRevision,
    required String paymentMethodCode,
  }) async {
    _requireUserId();
    final branch = branchId.trim();
    if (branch.isEmpty) {
      throw ArgumentError.value(branchId, 'branchId', 'must not be empty');
    }
    if (lines.isEmpty) {
      throw ArgumentError.value(lines, 'lines', 'must not be empty');
    }
    if (idempotencyKey.trim().isEmpty) {
      throw ArgumentError.value(
        idempotencyKey,
        'idempotencyKey',
        'must not be empty',
      );
    }

    final zoneId = deliveryZoneId?.trim() ?? '';
    final addressIdValue = addressId?.trim() ?? '';
    final coupon = couponCode?.trim() ?? '';
    final orderNote = note?.trim() ?? '';
    final rateLimit = await RateLimitClient().checkProtectedEndpoint(
      'place_order',
    );
    if (rateLimit != RateLimitCheckResult.allowed) {
      final message = switch (rateLimit) {
        RateLimitCheckResult.denied =>
          'place_order rate limit exceeded. Try again later.',
        RateLimitCheckResult.unauthenticated =>
          'Sign in before placing an order.',
        RateLimitCheckResult.unavailable =>
          'Order rate limit service is unavailable. Try again shortly.',
        RateLimitCheckResult.allowed => '',
      };
      throw StateError(message);
    }
    if (scheduledPickupAt != null && expectedTotal == null) {
      throw StateError('Scheduled pickup requires a server checkout quote.');
    }
    final response = await _rpc(
      scheduledPickupAt != null
          ? 'place_order_with_pickup_schedule'
          : 'place_order_with_quote',
      <String, dynamic>{
        'p_branch_id': branch,
        'p_lines': _cartLinePayload(lines),
        'p_idempotency_key': idempotencyKey,
        if (scheduledPickupAt == null) 'p_fulfillment_type': fulfillmentType,
        'p_expected_total': ?expectedTotal,
        'p_delivery_zone_id': zoneId.isEmpty ? null : zoneId,
        'p_address_id': addressIdValue.isEmpty ? null : addressIdValue,
        'p_coupon_code': coupon.isEmpty ? null : coupon,
        'p_note': orderNote.isEmpty ? null : orderNote,
        'p_subscription_run_id': subscriptionRunId,
        if (scheduledPickupAt != null)
          'p_scheduled_pickup_at': scheduledPickupAt.toUtc().toIso8601String(),
        'p_expected_cart_revision': expectedCartRevision,
        'p_payment_method_code': paymentMethodCode.trim().toLowerCase(),
      },
    ).timeout(const Duration(seconds: 20));

    final rows = response is List ? response : const [];
    if (rows.isEmpty) {
      throw StateError('place_order returned no row.');
    }
    final row = Db.asMap(rows.first as Map);
    return PlacedOrder(
      orderId: Db.text(row['order_id']),
      orderNumber: Db.text(row['order_number']),
      subtotal: Db.asDouble(row['subtotal']),
      discountTotal: Db.asDouble(row['discount_total']),
      deliveryFee: Db.asDouble(row['delivery_fee']),
      taxTotal: Db.asDouble(row['tax_total']),
      grandTotal: Db.asDouble(row['grand_total']),
      pointsEarned: (row['points_earned'] as num?)?.toInt() ?? 0,
      placedAt: DateTime.now(),
      productDiscountTotal: Db.asDouble(row['product_discount_total']),
    );
  }

  @override
  Future<CheckoutQuote> quoteCheckout({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String fulfillmentType,
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    required int expectedCartRevision,
  }) async {
    _requireUserId();
    final params = <String, dynamic>{
      'p_branch_id': branchId.trim(),
      'p_lines': _cartLinePayload(lines),
      'p_fulfillment_type': fulfillmentType,
    };
    params.addAll({
      'p_delivery_zone_id': deliveryZoneId?.trim().isNotEmpty == true
          ? deliveryZoneId!.trim()
          : null,
      'p_address_id': addressId?.trim().isNotEmpty == true
          ? addressId!.trim()
          : null,
      'p_coupon_code': couponCode?.trim().isNotEmpty == true
          ? couponCode!.trim()
          : null,
      'p_expected_cart_revision': expectedCartRevision,
    });
    final response = await _rpc('quote_checkout', params);
    if (response is! List || response.isEmpty || response.first is! Map) {
      throw StateError('quote_checkout returned no price.');
    }
    final row = Db.asMap(response.first as Map);
    final cartRevision = int.tryParse(row['cart_revision']?.toString() ?? '');
    if (cartRevision == null || cartRevision < 0) {
      throw StateError('quote_checkout returned no cart revision.');
    }
    return CheckoutQuote(
      subtotal: Db.asDouble(row['subtotal']),
      discountTotal: Db.asDouble(row['discount_total']),
      deliveryFee: Db.asDouble(row['delivery_fee']),
      taxTotal: Db.asDouble(row['tax_total']),
      grandTotal: Db.asDouble(row['grand_total']),
      currencyCode: Db.text(row['currency_code']),
      productDiscountTotal: Db.asDouble(row['product_discount_total']),
      cartRevision: cartRevision,
    );
  }

  static List<Map<String, dynamic>> _cartLinePayload(
    List<PlaceOrderLine> lines,
  ) => [
    for (final line in lines)
      <String, dynamic>{
        'product_id': line.productId,
        'quantity': line.quantity,
        'note': line.note,
        'option_value_ids': line.optionValueIds,
        if (line.bundleId?.trim().isNotEmpty ?? false)
          'bundle_id': line.bundleId!.trim(),
      },
  ];

  @override
  Future<void> cancelOrder(String orderId, {String? reason}) async {
    _requireUserId();
    if (orderId.isEmpty) {
      throw ArgumentError.value(orderId, 'orderId', 'must not be empty');
    }
    await _client.rpc(
      'cancel_order',
      params: {
        'p_order_id': orderId,
        if (reason?.trim().isNotEmpty ?? false) 'p_reason': reason!.trim(),
      },
    );
  }

  @override
  Future<List<OrderStatusEvent>> orderHistory(String orderId) async {
    _requireUserId();
    if (orderId.isEmpty) {
      throw ArgumentError.value(orderId, 'orderId', 'must not be empty');
    }
    final currentOrder = await _readClient
        .from('orders')
        .select('status')
        .eq('id', orderId)
        .maybeSingle();
    final rows =
        await _readClient
                .from('order_status_history')
                .select('from_status, to_status, note, created_at')
                .eq('order_id', orderId)
                .order('created_at')
            as List;
    final events = [
      for (final row in rows)
        if (row is Map<String, dynamic>) OrderStatusEvent.fromDatabase(row),
    ];
    // The status history is useful for timestamps, but the order header is the
    // source of truth for the current state. Older orders can have a missing or
    // delayed final history row, which otherwise leaves tracking at `pending`.
    final currentStatus = Db.textOrNull(currentOrder?['status']);
    if (currentStatus != null &&
        (events.isEmpty || events.last.toStatus != currentStatus)) {
      events.add(OrderStatusEvent(toStatus: currentStatus));
    }
    return events;
  }

  /// The one review this customer holds for this product, replaced rather than
  /// added: `engagement.product_reviews` is unique over (product_id, user_id).
  ///
  /// [orderId] is stored so the row keeps pointing at the purchase that earned
  /// it, and the language of the sentence follows the language the customer was
  /// reading when they wrote it — the table holds one column per language, and
  /// leaving the other null is what says the review was not written in it.
  @override
  Future<void> submitReview({
    required String productId,
    String? orderId,
    required int rating,
    String? body,
  }) async {
    if (productId.isEmpty) {
      throw ArgumentError.value(productId, 'productId', 'must not be empty');
    }
    if (rating < 1 || rating > 5) {
      throw ArgumentError.value(rating, 'rating', 'must be between 1 and 5');
    }
    final userId = _requireUserId();
    final text = body?.trim();
    final bodyColumn = AppLocale.instance.isArabic ? 'body_ar' : 'body_en';
    await _client.from('product_reviews').upsert(<String, dynamic>{
      'product_id': productId,
      'user_id': userId,
      if (orderId?.isNotEmpty ?? false) 'order_id': orderId,
      'rating': rating,
      if (text != null && text.isNotEmpty) bodyColumn: text,
    }, onConflict: 'product_id,user_id');
  }
}

/// Used when Supabase is unavailable or unconfigured.
///
/// There is deliberately no fake order history here: the old orders list
/// invented five orders from the compiled menu. An empty list is the only
/// honest offline answer for data that exists only on the server.
class LocalOrdersRepository implements OrdersRepository {
  const LocalOrdersRepository();

  @override
  Future<List<OrderItemModel>> listOrders({
    OrderStatus? status,
    int limit = 100,
  }) async => const [];

  @override
  Future<PlacedOrder> placeOrder({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String idempotencyKey,
    String fulfillmentType = 'pickup',
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    String? note,
  }) => Future.error(
    UnsupportedError(
      'Checkout needs the order backend. Connect Supabase and sign in first.',
    ),
  );

  @override
  Future<void> cancelOrder(String orderId, {String? reason}) => Future.error(
    UnsupportedError(
      'Order cancellation needs the order backend. '
      'Connect Supabase and sign in first.',
    ),
  );

  @override
  Future<List<OrderStatusEvent>> orderHistory(String orderId) async => const [];
}
