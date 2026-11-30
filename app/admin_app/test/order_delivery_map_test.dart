import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/orders/presentation/widgets/order_delivery_map.dart';

void main() {
  testWidgets('delivery map shows OpenStreetMap attribution', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OrderDeliveryMap(latitude: 24.7, longitude: 46.7),
        ),
      ),
    );

    expect(find.text('OpenStreetMap contributors'), findsOneWidget);
  });
}
