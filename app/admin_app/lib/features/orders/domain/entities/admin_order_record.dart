import 'admin_order_item.dart';
import 'admin_order_json.dart';
import 'admin_subscription_pickup.dart';
import 'admin_subscription_preorder.dart';

class AdminOrder {
  const AdminOrder({
    required this.id,
    required this.orderNumber,
    this.userId,
    this.customerName,
    this.customerEmail,
    this.customerAvatarUrl,
    this.customerPhone,
    this.branchId,
    this.paymentMethodId,
    this.paymentMethodLabelAr,
    this.paymentMethodLabelEn,
    this.paymentProvider,
    this.canCollectPickupCash = false,
    this.branchNameAr,
    this.branchNameEn,
    this.branchLatitude,
    this.branchLongitude,
    this.deliveryAddressSnapshot,
    required this.fulfillmentType,
    required this.status,
    required this.paymentStatus,
    required this.subtotal,
    required this.discountTotal,
    required this.deliveryFee,
    required this.taxTotal,
    required this.grandTotal,
    this.placedAt,
    this.scheduledPickupAt,
    this.subscriptionPreorder,
    this.subscriptionPickup,
    this.items = const <AdminOrderItem>[],
  });

  final String id, orderNumber;
  final String? userId, customerName, customerEmail, customerAvatarUrl;
  final String? customerPhone, branchId, paymentMethodId, branchNameAr;
  final String? paymentMethodLabelAr, paymentMethodLabelEn;
  final String? paymentProvider;
  final bool canCollectPickupCash;
  final String? branchNameEn;
  final double? branchLatitude, branchLongitude;
  final Map<String, dynamic>? deliveryAddressSnapshot;
  final String fulfillmentType, status, paymentStatus;
  final double subtotal, discountTotal, deliveryFee, taxTotal, grandTotal;
  final DateTime? placedAt;
  final DateTime? scheduledPickupAt;
  final AdminSubscriptionPreorder? subscriptionPreorder;
  final AdminSubscriptionPickup? subscriptionPickup;
  final List<AdminOrderItem> items;

  bool get isSubscriptionPickup => subscriptionPickup != null;

  List<String>? get subscriptionPickupAllowedStatuses =>
      switch (subscriptionPickup?.status) {
        'pending' => const ['preparing', 'cancelled'],
        'preparing' => const ['ready', 'cancelled'],
        'ready' => const ['completed', 'cancelled'],
        null => null,
        _ => const <String>[],
      };

  /// Supported refund paths are intentionally tied to the recorded capture.
  String? get refundMethod => switch (paymentProvider) {
    'pos_counter' => 'counter',
    'moyasar' => 'moyasar',
    _ => null,
  };

  factory AdminOrder.fromJson(Map<String, dynamic> json) =>
      AdminOrderJson.parse(json);
}
