import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';

/// Thrown when order history is requested without a signed-in customer.
///
/// Order rows are owned by `auth.uid()` and the bridge grants them to
/// `authenticated` only. Anonymous callers legitimately have no history, so a
/// distinct exception lets the UI offer sign-in instead of reporting an empty
/// list or a database error.
class OrderSignInRequiredException implements Exception {
  const OrderSignInRequiredException();

  @override
  String toString() => 'Sign in to view order history.';
}

/// One cart line as the server needs it: identity and quantity only.
///
/// The client never sends a price. `place_order` re-prices every line from the
/// catalogue, so a tampered or stale device price cannot reach an invoice.
class PlaceOrderLine {
  const PlaceOrderLine({
    required this.productId,
    required this.quantity,
    this.note = '',
    this.optionValueIds = const [],
    this.bundleId,
  });

  final String productId;
  final int quantity;
  final String note;
  final List<String> optionValueIds;

  /// Set when this line is a bundle component, so the server keeps charging
  /// its share of the bundle price instead of the shelf price.
  final String? bundleId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'product_id': productId,
    'quantity': quantity,
    'note': note,
    'option_value_ids': optionValueIds,
    if (bundleId?.trim().isNotEmpty ?? false) 'bundle_id': bundleId!.trim(),
  };
}

/// The server's answer to a successful `place_order`.
///
/// Totals are the server's own arithmetic, not the client's: the receipt must
/// show what was actually persisted.
class PlacedOrder {
  const PlacedOrder({
    required this.orderId,
    required this.orderNumber,
    required this.subtotal,
    required this.discountTotal,
    required this.deliveryFee,
    required this.taxTotal,
    required this.grandTotal,
    required this.pointsEarned,
    required this.placedAt,
    this.productDiscountTotal = 0,
  });

  final String orderId;
  final String orderNumber;
  final double subtotal;

  /// The coupon.
  final double discountTotal;

  /// The product discount. It is already inside [subtotal].
  final double productDiscountTotal;

  final double deliveryFee;
  final double taxTotal;
  final double grandTotal;
  final int pointsEarned;
  final DateTime placedAt;
}

/// Authoritative checkout prices returned by the same database rules used to
/// persist the invoice.
class CheckoutQuote {
  const CheckoutQuote({
    required this.subtotal,
    required this.discountTotal,
    required this.deliveryFee,
    required this.taxTotal,
    required this.grandTotal,
    required this.currencyCode,
    this.productDiscountTotal = 0,
    this.cartRevision,
  });

  final double subtotal;

  /// The coupon.
  final double discountTotal;

  /// The product discount. It is already inside [subtotal], so it is a
  /// separate figure: the invoice shows the price before the discount, then
  /// the discount, and the subtotal is what is left.
  final double productDiscountTotal;

  final double deliveryFee;
  final double taxTotal;
  final double grandTotal;
  final String currencyCode;
  final int? cartRevision;
}

/// Customer-facing order history.
///
/// The implementation returns frozen invoice lines. Every name and price comes
/// from `orders.order_items`, never from the live catalogue, so repricing a
/// product does not rewrite history.
abstract class OrdersRepository {
  /// Most recent lines first. When [status] is supplied, only lines whose
  /// order header is in that customer-facing bucket are returned.
  Future<List<OrderItemModel>> listOrders({
    OrderStatus? status,
    int limit = 100,
  });

  /// Replaces the server cart and places its order in one server transaction.
  ///
  /// [idempotencyKey] stays fixed across retries of this logical purchase and
  /// changes for a new purchase. [lines] carry no price: the server validates
  /// options and re-prices from the catalogue before creating the order.
  Future<PlacedOrder> placeOrder({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String idempotencyKey,
    String fulfillmentType = 'pickup',
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    String? note,
  });

  /// Cancels the whole order header. There is no supported customer transition
  /// other than cancellation.
  Future<void> cancelOrder(String orderId, {String? reason});

  /// Status transitions recorded by the server, oldest first.
  Future<List<OrderStatusEvent>> orderHistory(String orderId);
}

/// Optional read of one order's frozen lines by id.
///
/// A notification names an order and carries no rows of its own, and that id
/// can point at an order older than any window the list reads, so a repository
/// that can ask the server for one order answers it in one owner-scoped query
/// instead of scanning recent lines and hoping the order is in the window.
///
/// Separate from [OrdersRepository] for the same reason as
/// [CheckoutQuoteRepository]: local fakes and the read-only fallback keep their
/// smaller contract and do not have to implement a lookup they cannot serve.
abstract interface class OrderLinesRepository {
  /// The lines of [orderId], oldest first, or an empty list when the id is not
  /// an order of the signed-in customer. The read stays owner-scoped, so
  /// another customer's id is an empty list rather than their receipt.
  Future<List<OrderItemModel>> orderLines(String orderId);
}

/// Optional, customer-owned access to the issued invoice for an order.
///
/// Implementations must use the server authorization boundary rather than
/// constructing a storage URL from an order or invoice id.
abstract interface class OrderInvoiceRepository {
  /// Returns an invoice only when it belongs to the signed-in customer, or
  /// `null` while no invoice has been issued for this order.
  Future<OrderInvoice?> invoiceForOrder(
    String orderId, {
    String intent = 'view',
    String artifact = 'pdfa3_xml',
  });

  Future<OrderInvoiceAdjustment?> invoiceAdjustmentDocument(
    OrderInvoiceAdjustment adjustment, {
    String intent = 'view',
    String artifact = 'pdfa3_xml',
  });
}

class OrderInvoiceAdjustment {
  const OrderInvoiceAdjustment({
    required this.adjustmentId,
    required this.adjustmentNumber,
    required this.documentType,
    required this.status,
    required this.amount,
    required this.currencyCode,
    required this.documentStatus,
    this.issuedAt,
    this.documentUrl,
    this.xmlDocumentUrl,
    this.deliveryHistory = const [],
  });

  final String adjustmentId;
  final String adjustmentNumber;
  final String documentType;
  final String status;
  final double amount;
  final String currencyCode;
  final String documentStatus;
  final DateTime? issuedAt;
  final String? documentUrl;
  final String? xmlDocumentUrl;
  final List<Map<String, dynamic>> deliveryHistory;

  OrderInvoiceAdjustment withDocument({
    required String documentStatus,
    String? documentUrl,
    String? xmlDocumentUrl,
    List<Map<String, dynamic>> deliveryHistory = const [],
  }) => OrderInvoiceAdjustment(
    adjustmentId: adjustmentId,
    adjustmentNumber: adjustmentNumber,
    documentType: documentType,
    status: status,
    amount: amount,
    currencyCode: currencyCode,
    documentStatus: documentStatus,
    issuedAt: issuedAt,
    documentUrl: documentUrl,
    xmlDocumentUrl: xmlDocumentUrl,
    deliveryHistory: deliveryHistory,
  );

  Uri? get secureDocumentUri => _secureUri(documentUrl);
  Uri? get secureXmlDocumentUri => _secureUri(xmlDocumentUrl);

  Uri? _secureUri(String? value) {
    final uri = Uri.tryParse(value?.trim() ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri;
  }

  factory OrderInvoiceAdjustment.fromJson(Map<String, dynamic> json) {
    final amountValue = json['amount'];
    final rawHistory = json['delivery_history'];
    return OrderInvoiceAdjustment(
      adjustmentId: json['adjustment_id']?.toString() ?? '',
      adjustmentNumber: json['adjustment_number']?.toString() ?? '',
      documentType: json['document_type']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      amount: amountValue is num
          ? amountValue.toDouble()
          : double.tryParse('$amountValue') ?? 0,
      currencyCode: json['currency_code']?.toString() ?? 'SAR',
      documentStatus: json['document_status']?.toString() ?? 'pending',
      issuedAt: DateTime.tryParse(json['issued_at']?.toString() ?? ''),
      documentUrl: json['document_url']?.toString(),
      xmlDocumentUrl: json['xml_document_url']?.toString(),
      deliveryHistory: (rawHistory is List ? rawHistory : const [])
          .whereType<Map>()
          .map((event) => Map<String, dynamic>.from(event))
          .toList(growable: false),
    );
  }
}

/// The customer-safe invoice response returned by `my_order_invoice`.
class OrderInvoice {
  const OrderInvoice({
    required this.invoiceId,
    required this.invoiceNumber,
    required this.invoiceType,
    required this.status,
    required this.currencyCode,
    required this.snapshot,
    this.issuedAt,
    this.documentStatus = 'pending',
    this.documentUrl,
    this.xmlDocumentUrl,
    this.deliveryHistory = const [],
    this.adjustments = const [],
  });

  final String invoiceId;
  final String invoiceNumber;
  final String invoiceType;
  final String status;
  final DateTime? issuedAt;
  final String currencyCode;
  final Map<String, dynamic> snapshot;

  /// A server-authorized, short-lived signed URL. Never synthesize this from
  /// an object path or expose a public bucket URL from the client.
  final String? documentUrl;
  final String? xmlDocumentUrl;
  final String documentStatus;
  final List<Map<String, dynamic>> deliveryHistory;
  final List<OrderInvoiceAdjustment> adjustments;

  OrderInvoice withAdjustments(List<OrderInvoiceAdjustment> value) =>
      OrderInvoice(
        invoiceId: invoiceId,
        invoiceNumber: invoiceNumber,
        invoiceType: invoiceType,
        status: status,
        currencyCode: currencyCode,
        snapshot: snapshot,
        issuedAt: issuedAt,
        documentStatus: documentStatus,
        documentUrl: documentUrl,
        xmlDocumentUrl: xmlDocumentUrl,
        deliveryHistory: deliveryHistory,
        adjustments: value,
      );

  bool get isIssued =>
      status.trim().toLowerCase() == 'issued' &&
      invoiceNumber.trim().isNotEmpty &&
      issuedAt != null;

  Uri? get secureDocumentUri {
    if (!isIssued) return null;
    final value = documentUrl?.trim() ?? '';
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri;
  }

  Uri? get secureXmlDocumentUri {
    if (!isIssued) return null;
    final value = xmlDocumentUrl?.trim() ?? '';
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri;
  }

  double? get taxableAmount => _snapshotNumber(const [
    'taxable_amount',
    'taxable_total',
    'taxable_base',
  ]);

  double? get vatAmount =>
      _snapshotNumber(const ['vat_amount', 'vat_total', 'tax_amount']);

  double? get taxRate => _snapshotNumber(const ['tax_rate', 'vat_rate']);

  bool? get taxIncluded => _snapshotFlag(const ['tax_included']);

  /// The QR payload the server froze into the invoice snapshot, when it
  /// provided one. The current snapshot carries no QR field — the official
  /// ZATCA QR is generated into the PDF document server-side — so this is
  /// normally null and no QR may be fabricated from other invoice fields.
  String? get qrPayload {
    if (!isIssued) return null;
    for (final source in [snapshot, _nestedTotals]) {
      for (final key in const ['qr_code', 'qr_payload', 'zatca_qr', 'qr']) {
        final value = source[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
    }
    return null;
  }

  double? _snapshotNumber(List<String> keys) {
    for (final source in [snapshot, _nestedTotals]) {
      for (final key in keys) {
        final value = source[key];
        if (value is num) return value.toDouble();
        if (value is String) {
          final parsed = double.tryParse(value);
          if (parsed != null) return parsed;
        }
      }
    }
    return null;
  }

  bool? _snapshotFlag(List<String> keys) {
    for (final source in [snapshot, _nestedTotals]) {
      for (final key in keys) {
        final value = source[key];
        if (value is bool) return value;
        if (value is num) return value != 0;
        if (value is String) {
          final normalized = value.trim().toLowerCase();
          if (normalized == 'true' || normalized == '1') return true;
          if (normalized == 'false' || normalized == '0') return false;
        }
      }
    }
    return null;
  }

  Map<String, dynamic> get _nestedTotals {
    final value = snapshot['totals'];
    if (value is Map) return Map<String, dynamic>.from(value);
    return const <String, dynamic>{};
  }

  factory OrderInvoice.fromJson(Map<String, dynamic> json) {
    final rawSnapshot = json['snapshot'];
    final snapshot = rawSnapshot is Map
        ? Map<String, dynamic>.from(rawSnapshot)
        : const <String, dynamic>{};
    final rawDate = json['issued_at']?.toString();
    return OrderInvoice(
      invoiceId: json['invoice_id']?.toString() ?? '',
      invoiceNumber: json['invoice_number']?.toString() ?? '',
      invoiceType: json['invoice_type']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      issuedAt: rawDate == null ? null : DateTime.tryParse(rawDate),
      currencyCode: json['currency_code']?.toString().trim().isNotEmpty == true
          ? json['currency_code'].toString()
          : 'SAR',
      snapshot: snapshot,
      documentStatus: json['document_status']?.toString() ?? 'pending',
      documentUrl: json['document_url']?.toString(),
      xmlDocumentUrl: json['xml_document_url']?.toString(),
      deliveryHistory:
          (json['delivery_history'] is List
                  ? json['delivery_history'] as List
                  : const [])
              .whereType<Map>()
              .map((event) => Map<String, dynamic>.from(event))
              .toList(growable: false),
      adjustments:
          (json['adjustments'] is List ? json['adjustments'] as List : const [])
              .whereType<Map>()
              .map(
                (item) => OrderInvoiceAdjustment.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList(growable: false),
    );
  }
}

/// Optional server pricing capability, separate so local fakes and
/// read-only order repositories keep their smaller contract.
abstract interface class CheckoutQuoteRepository {
  Future<CheckoutQuote> quoteCheckout({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String fulfillmentType,
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    required int expectedCartRevision,
  });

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
  });
}

/// Optional write of a product review.
///
/// A review belongs to a product, not to the order that produced it: the server
/// stores one row per customer and product, so a second purchase of the same
/// drink updates the first review instead of piling up a second one.
///
/// Separate from [OrdersRepository] for the same reason as
/// [OrderLinesRepository]: the read-only fallback has no backend to write to and
/// must not be forced to promise one.
abstract interface class ReviewRepository {
  /// Stores [rating] (1-5) and the optional [body] for [productId].
  ///
  /// Throws [OrderSignInRequiredException] when nobody is signed in: the row is
  /// owned by `auth.uid()`, and the server refuses one that names anyone else.
  Future<void> submitReview({
    required String productId,
    String? orderId,
    required int rating,
    String? body,
  });
}
