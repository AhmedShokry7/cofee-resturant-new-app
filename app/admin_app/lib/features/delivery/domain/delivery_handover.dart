import 'delivery_models.dart';

List<String> deliveryNextStatuses(String status) => switch (status) {
  'assigned' => ['picked_up'],
  'picked_up' => ['out_for_delivery', 'failed'],
  'out_for_delivery' => [
    'delivered',
    'customer_unavailable',
    'customer_refused',
    'invalid_address',
    'failed',
  ],
  'failed' ||
  'customer_unavailable' ||
  'customer_refused' ||
  'invalid_address' => ['returning_to_branch'],
  'returning_to_branch' => ['returned_to_branch'],
  _ => const [],
};

String? normalizeWhatsAppPhone(String value) {
  var digits = value.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.startsWith('00')) digits = '+${digits.substring(2)}';
  if (digits.startsWith('+')) {
    digits = digits.substring(1);
  } else if (digits.startsWith('05') && digits.length == 10) {
    digits = '966${digits.substring(1)}';
  } else if (digits.startsWith('5') && digits.length == 9) {
    digits = '966$digits';
  } else {
    return null;
  }
  if (!RegExp(r'^[1-9][0-9]{7,14}$').hasMatch(digits)) return null;
  return digits;
}

String deliveryHandoverMessage(DeliveryOrder order, {required bool arabic}) {
  final coordinates = order.location;
  final map = order.mapsUrl;
  final lines = <String>[
    if (arabic) ...[
      'طلب توصيل جديد ☕',
      if (order.number.isNotEmpty) 'رقم الطلب: #${order.number}',
      if (order.branch.isNotEmpty) 'الفرع: ${order.branch}',
      if (order.customer.isNotEmpty ||
          order.phone.isNotEmpty ||
          order.address.isNotEmpty)
        'معلومات العميل:',
      if (order.customer.isNotEmpty) 'الاسم: ${order.customer}',
      if (order.phone.isNotEmpty) 'الهاتف: ${order.phone}',
      if (order.address.isNotEmpty) 'العنوان: ${order.address}',
      if (coordinates.isNotEmpty) 'الإحداثيات: $coordinates',
      if (map != null) 'موقع العميل: $map',
      if (order.paymentMethod.isNotEmpty || order.paymentStatus.isNotEmpty)
        'الدفع: ${order.paymentMethod} (${order.paymentStatus})',
      if (order.paymentCode == 'cash' && order.hasCashDue)
        'المبلغ المطلوب تحصيله: ${order.cashDue} ر.س',
      if (order.deliveryNotes.trim().isNotEmpty)
        'ملاحظات التوصيل: ${order.deliveryNotes.trim()}',
      if (order.readiness.isNotEmpty) 'حالة الطلب: ${order.readiness}',
      if (order.branchAddress.isNotEmpty) 'الاستلام من: ${order.branchAddress}',
    ],
    if (!arabic) ...[
      'New delivery order ☕',
      if (order.number.isNotEmpty) 'Order: #${order.number}',
      if (order.branch.isNotEmpty) 'Branch: ${order.branch}',
      if (order.customer.isNotEmpty ||
          order.phone.isNotEmpty ||
          order.address.isNotEmpty)
        'Customer:',
      if (order.customer.isNotEmpty) 'Name: ${order.customer}',
      if (order.phone.isNotEmpty) 'Phone: ${order.phone}',
      if (order.address.isNotEmpty) 'Address: ${order.address}',
      if (coordinates.isNotEmpty) 'Coordinates: $coordinates',
      if (map != null) 'Customer location: $map',
      if (order.paymentMethod.isNotEmpty || order.paymentStatus.isNotEmpty)
        'Payment: ${order.paymentMethod} (${order.paymentStatus})',
      if (order.paymentCode == 'cash' && order.hasCashDue)
        'Cash to collect: ${order.cashDue} SAR',
      if (order.deliveryNotes.trim().isNotEmpty)
        'Delivery notes: ${order.deliveryNotes.trim()}',
      if (order.readiness.isNotEmpty) 'Order readiness: ${order.readiness}',
      if (order.branchAddress.isNotEmpty) 'Pickup from: ${order.branchAddress}',
    ],
  ];
  return lines.join('\n');
}
