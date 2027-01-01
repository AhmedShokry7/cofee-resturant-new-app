import 'dart:io';

import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_summary_metric_data.dart';
import 'package:flutter/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  benchmarkOrders();
  exit(0);
}

void benchmarkOrders() {
  final now = DateTime.now();
  final rows = List.generate(
    10000,
    (i) => AdminOrder(
      id: '$i',
      orderNumber: '$i',
      branchId: 'b${i % 3}',
      fulfillmentType: 'pickup',
      status: i.isEven ? 'pending' : 'out_for_delivery',
      paymentStatus: i % 5 == 0 ? 'unpaid' : 'paid',
      subtotal: 10,
      discountTotal: 0,
      deliveryFee: 0,
      taxTotal: 0,
      grandTotal: 10,
      placedAt: now.subtract(Duration(days: i % 90, seconds: 1)),
    ),
  );
  for (final branch in ['', 'b1']) {
    final samples = <int>[];
    for (var run = 0; run < 25; run++) {
      final clock = Stopwatch()..start();
      final metrics = OrderSummaryMetricDataBuilder.build(rows, branch);
      clock.stop();
      if (run == 0) stdout.writeln(metrics.map((m) => m.value).join('|'));
      if (run >= 5) samples.add(clock.elapsedMicroseconds);
    }
    samples.sort();
    stdout.writeln('summary $branch us $samples');
  }
}
