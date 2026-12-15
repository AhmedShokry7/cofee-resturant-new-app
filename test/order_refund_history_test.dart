import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/orders/presentation/views/widgets/order_refund_history.dart';

void main() {
  testWidgets(
    'history reads on demand and never labels uncertain claims confirmed',
    (tester) async {
      int calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderRefundHistory(
              orderId: 'fixture',
              load: (offset) async {
                calls++;
                return [
                  for (final status in ['unknown', 'succeeded'])
                    {
                      'status': status,
                      'amount': '3.00',
                      'currency': 'SAR',
                      'reference': status,
                    },
                ];
              },
            ),
          ),
        ),
      );
      expect(calls, 0);
      await tester.tap(find.text('Refund history'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('Awaiting verification · 3.00 SAR'), findsOneWidget);
      expect(find.text('Refund confirmed · 3.00 SAR'), findsOneWidget);
    },
  );
}
