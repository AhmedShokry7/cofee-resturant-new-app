import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/features/delivery/data/delivery_repository.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';
import 'package:admin_app/features/delivery/presentation/delivery_cash_collection_control.dart';

void main() {
  late DeliveryRepository repository;

  setUp(() {
    repository = DeliveryRepository(
      SupabaseClient('https://example.test', 'test-anon-key'),
    );
  });

  testWidgets('explicit COD confirmation explains delivery is not payment', (
    tester,
  ) async {
    final order = DeliveryOrder({
      'id': 'order-1',
      'payment_method_code': 'cash',
      'payment_status': 'unpaid',
      'cash_due': 45.5,
      'delivery_status': 'delivered',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeliveryCashCollectionControl(
            order: order,
            repository: repository,
            onSaved: () {},
          ),
        ),
      ),
    );

    expect(find.textContaining('45.5'), findsOneWidget);
    await tester.tap(find.textContaining('45.5'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Completing delivery does not record payment'),
      findsOneWidget,
    );
    expect(find.text('Confirm collection'), findsOneWidget);
  });

  testWidgets('prepaid and card orders do not show cash collection controls', (
    tester,
  ) async {
    final orders = [
      DeliveryOrder({
        'id': 'prepaid',
        'payment_method_code': 'cash',
        'payment_status': 'paid',
        'cash_due': 0,
        'delivery_status': 'delivered',
      }),
      DeliveryOrder({
        'id': 'card',
        'payment_method_code': 'card',
        'payment_status': 'unpaid',
        'cash_due': 40,
        'delivery_status': 'delivered',
      }),
    ];
    for (final order in orders) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DeliveryCashCollectionControl(
              order: order,
              repository: repository,
              onSaved: () {},
            ),
          ),
        ),
      );
      expect(find.text('Confirm collection'), findsNothing);
    }
  });
}
