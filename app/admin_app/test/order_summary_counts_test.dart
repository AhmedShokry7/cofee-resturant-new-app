import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_summary_metric_counts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('branch totals include undated orders and periods are half open', () {
    final now = DateTime(2026, 10, 10, 12);
    AdminOrder order(int? days, {String branch = 'a', bool paid = true}) =>
        AdminOrder(
          id: '$days',
          orderNumber: '$days',
          branchId: branch,
          fulfillmentType: 'pickup',
          status: paid ? 'out_for_delivery' : 'pending',
          paymentStatus: paid ? 'paid' : 'unpaid',
          subtotal: 10,
          discountTotal: 0,
          deliveryFee: 0,
          taxTotal: 0,
          grandTotal: 10,
          placedAt: days == null ? null : now.subtract(Duration(days: days)),
        );
    final results = OrderSummaryMetricCounts.summarize(
      [
        order(null),
        order(0, paid: false),
        order(30),
        order(60),
        order(61),
        order(1, branch: 'b'),
      ],
      'a',
      now,
    );
    expect(results.scoped.length, 5);
    expect(results.scoped.paid, 40);
    expect(results.scoped.shipped, 4);
    expect(results.scoped.awaiting, 1);
    expect(results.scoped.newToday, 1);
    for (final period in [results.current, results.previous]) {
      expect(period.length, 1);
      expect(period.paid, 10);
      expect(period.shipped, 1);
    }
  });
}
