import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/delivery/domain/delivery_handover.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';

void main() {
  test('normalizes Saudi and international WhatsApp numbers', () {
    expect(normalizeWhatsAppPhone('050 123 4567'), '966501234567');
    expect(normalizeWhatsAppPhone('+1 (415) 555-0134'), '14155550134');
    expect(normalizeWhatsAppPhone('not a phone'), isNull);
  });

  test('generates map link and message only from order snapshot data', () {
    final order = DeliveryOrder({
      'order_number': 'A-42',
      'branch_name_en': 'North',
      'branch_address': 'Branch Street',
      'status': 'ready',
      'payment_method_en': 'Cash',
      'payment_method_code': 'cash',
      'payment_status': 'unpaid',
      'cash_due': 37.5,
      'customer_name': 'A Customer',
      'customer_phone': '+966501234567',
      'customer_note': 'Ring once',
      'address': {
        'label': 'Home',
        'details': '12 Palm Street',
        'latitude': 24.7,
        'longitude': 46.6,
      },
    });
    expect(order.mapsUrl, contains('24.7%2C46.6'));
    final message = deliveryHandoverMessage(order, arabic: false);
    expect(message, contains('A Customer'));
    expect(message, contains('Ring once'));
    expect(message, contains('37.5 SAR'));
    expect(message, contains(order.mapsUrl!));
  });

  test(
    'omits invalid coordinates and does not request cash for non-cash orders',
    () {
      final order = DeliveryOrder({
        'order_number': 'A-43',
        'payment_method_code': 'card',
        'payment_status': 'unpaid',
        'cash_due': 20,
        'address': {'latitude': 120, 'longitude': 10},
      });
      final message = deliveryHandoverMessage(order, arabic: false);
      expect(order.mapsUrl, isNull);
      expect(message, isNot(contains('Cash to collect')));
      expect(message, isNot(contains('Customer location')));
    },
  );

  test('exposes only valid next delivery lifecycle actions', () {
    expect(deliveryNextStatuses('assigned'), ['picked_up']);
    expect(deliveryNextStatuses('out_for_delivery'), [
      'delivered',
      'customer_unavailable',
      'customer_refused',
      'invalid_address',
      'failed',
    ]);
    expect(deliveryNextStatuses('customer_refused'), ['returning_to_branch']);
    expect(deliveryNextStatuses('returning_to_branch'), ['returned_to_branch']);
    expect(deliveryNextStatuses('returned_to_branch'), isEmpty);
    expect(deliveryNextStatuses('delivered'), isEmpty);
  });

  test(
    'cash due stays explicit and prepaid or card orders have no COD due',
    () {
      final unpaidCash = DeliveryOrder({
        'payment_method_code': 'cash',
        'cash_due': 25.5,
      });
      final prepaidCash = DeliveryOrder({
        'payment_method_code': 'cash',
        'payment_status': 'paid',
        'cash_due': 0,
      });
      final unpaidCard = DeliveryOrder({
        'payment_method_code': 'card',
        'cash_due': 25.5,
      });
      expect(unpaidCash.cashCollectionRequired, isTrue);
      expect(prepaidCash.cashCollectionRequired, isFalse);
      expect(unpaidCard.cashCollectionRequired, isFalse);
    },
  );
}
