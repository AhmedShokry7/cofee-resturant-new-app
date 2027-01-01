import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/core/models/order_status_codes.dart';

class OrderSummaryMetricCounts {
  int length = 0;
  int shipped = 0;
  double paid = 0;
  int awaiting = 0;
  int newToday = 0;

  void _add(AdminOrder order) {
    length++;
    if (order.paymentStatus == 'paid') paid += order.grandTotal;
    if (order.status == OrderStatusCodes.outForDelivery) shipped++;
  }

  static ({
    OrderSummaryMetricCounts scoped,
    OrderSummaryMetricCounts current,
    OrderSummaryMetricCounts previous,
  })
  summarize(Iterable<AdminOrder> orders, String branchId, DateTime now) {
    final scoped = OrderSummaryMetricCounts();
    final current = OrderSummaryMetricCounts();
    final previous = OrderSummaryMetricCounts();
    final currentStart = now.subtract(const Duration(days: 30));
    final previousStart = now.subtract(const Duration(days: 60));
    for (final order in orders) {
      if (branchId.isNotEmpty && order.branchId != branchId) continue;
      scoped._add(order);
      final placed = order.placedAt;
      if (_awaiting(order)) {
        scoped.awaiting++;
        if (_isToday(placed?.toLocal(), now)) scoped.newToday++;
      }
      if (placed == null ||
          !placed.isBefore(now) ||
          placed.isBefore(previousStart)) {
        continue;
      }
      (placed.isBefore(currentStart) ? previous : current)._add(order);
    }
    return (scoped: scoped, current: current, previous: previous);
  }

  static bool _awaiting(AdminOrder order) => const {
    OrderStatusCodes.pending,
    OrderStatusCodes.confirmed,
  }.contains(order.status);

  static bool _isToday(DateTime? placed, DateTime now) =>
      placed != null &&
      placed.year == now.year &&
      placed.month == now.month &&
      placed.day == now.day;
}
