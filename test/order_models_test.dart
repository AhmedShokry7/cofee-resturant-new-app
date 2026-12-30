import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';

void main() {
  test('customer order labels show only the final six digits', () {
    AppLocale.instance.debugSet(AppLanguage.english);
    expect(S.compactOrderNumber('ORD-2026-000123'), '000123');
    expect(S.orderNumber('ORD-2026-000123'), 'Order #000123');
    expect(
      S.subscriptionPreorderNumber('PRE-2026-7654321'),
      'Order number: 654321',
    );
    expect(S.compactOrderNumber('4821'), '4821');

    AppLocale.instance.debugSet(AppLanguage.arabic);
    expect(S.orderNumber('ORD-2026-000123'), 'طلب رقم 000123');
    AppLocale.instance.debugSet(AppLanguage.english);
  });

  test('operational statuses map to the three customer buckets', () {
    AppLocale.instance.debugSet(AppLanguage.english);
    expect(OrderStatus.fromDatabase('pending'), OrderStatus.active);
    expect(OrderStatus.fromDatabase('confirmed'), OrderStatus.active);
    expect(OrderStatus.fromDatabase('preparing'), OrderStatus.active);
    expect(OrderStatus.fromDatabase('ready'), OrderStatus.active);
    expect(OrderStatus.fromDatabase('out_for_delivery'), OrderStatus.active);
    expect(OrderStatus.fromDatabase('completed'), OrderStatus.completed);
    expect(OrderStatus.fromDatabase('cancelled'), OrderStatus.cancelled);
    expect(() => OrderStatus.fromDatabase('refunded'), throwsFormatException);
  });

  test('invoice lines keep their frozen price when the catalogue moves', () {
    AppLocale.instance.debugSet(AppLanguage.english);
    final line = OrderItemModel.fromDatabase(
      order: {
        'id': 'order-1',
        'order_number': '1007',
        'status': 'completed',
        'placed_at': '2026-10-01T10:00:00Z',
      },
      item: {
        'id': 'line-1',
        'product_id': 'product-1',
        'product_name_ar': 'لاتيه',
        'product_name_en': 'Latte',
        'sku_snapshot': 'LATTE',
        'image_snapshot': 'assets/images/product.png',
        'unit_price': 35,
        'quantity': 2,
        'line_total': 70,
        'note': 'Large',
        'created_at': '2026-10-01T10:00:00Z',
      },
    );

    final currentCatalogueRow = ProductModel(
      id: 'product-1',
      nameEn: 'Latte',
      nameAr: 'لاتيه',
      price: 999,
      image: AppImages.product,
    );

    expect(line.chargedUnit, 35);
    expect(line.chargedTotal, 70);
    expect(line.displayNumber, '1007');
    expect(currentCatalogueRow.price, 999);
  });

  test('a deleted product still renders as an invoice line', () {
    AppLocale.instance.debugSet(AppLanguage.english);
    final line = OrderItemModel.fromDatabase(
      order: {
        'id': 'order-2',
        'order_number': '1008',
        'status': 'cancelled',
        'placed_at': '2026-10-02T10:00:00Z',
      },
      item: {
        'id': 'line-2',
        'product_id': null,
        'product_name_ar': '',
        'product_name_en': '',
        'sku_snapshot': 'OLD',
        'image_snapshot': null,
        'unit_price': 20,
        'quantity': 1,
        'line_total': 20,
        'note': '',
        'created_at': '2026-10-02T10:00:00Z',
      },
    );

    expect(line.product.id, contains('removed-product'));
    expect(line.product.name, 'Removed product');
    expect(line.product.image, AppImages.product);
    expect(line.status, OrderStatus.cancelled);
  });

  test('order history retains pickup appointment and selected option ids', () {
    final line = OrderItemModel.fromDatabase(
      order: {
        'id': 'order-pickup',
        'order_number': '1010',
        'status': 'confirmed',
        'fulfillment_type': 'pickup',
        'scheduled_pickup_at': '2026-11-27T10:30:00Z',
      },
      item: {
        'id': 'line-pickup',
        'product_id': 'product-1',
        'product_name_en': 'Latte',
        'unit_price': 12,
        'quantity': 1,
        'line_total': 12,
      },
      optionValueIds: const ['size-large-id'],
    );

    expect(line.scheduledPickupAt?.toUtc(), DateTime.utc(2026, 11, 27, 10, 30));
    expect(line.optionValueIds, ['size-large-id']);
  });

  test('tracking follows server history instead of fixed steps', () {
    AppLocale.instance.debugSet(AppLanguage.english);
    final steps = OrderTrackingSteps.forOrder(
      databaseStatus: 'preparing',
      fulfillmentType: 'delivery',
      events: [
        OrderStatusEvent(
          toStatus: 'pending',
          changedAt: DateTime.utc(2026, 10, 1, 10),
        ),
        OrderStatusEvent(
          fromStatus: 'pending',
          toStatus: 'confirmed',
          changedAt: DateTime.utc(2026, 10, 1, 10, 5),
        ),
        OrderStatusEvent(
          fromStatus: 'confirmed',
          toStatus: 'preparing',
          changedAt: DateTime.utc(2026, 10, 1, 10, 12),
        ),
      ],
      placedAt: DateTime.utc(2026, 10, 1, 10),
    );

    expect(steps.map((step) => step.title), [
      'Order placed',
      'Order confirmed',
      'Preparing',
      'Ready for delivery',
      'Out for delivery',
      'Completed',
    ]);
    expect(steps.take(3).every((step) => step.done), isTrue);
    expect(steps.skip(3).every((step) => !step.done), isTrue);
    expect(steps.first.date, isNotEmpty);
  });

  test('cancelled tracking shows placement and cancellation only', () {
    AppLocale.instance.debugSet(AppLanguage.english);
    final steps = OrderTrackingSteps.forOrder(
      databaseStatus: 'cancelled',
      fulfillmentType: 'pickup',
      events: [
        OrderStatusEvent(
          toStatus: 'cancelled',
          changedAt: DateTime.utc(2026, 10, 2, 11),
        ),
      ],
      placedAt: DateTime.utc(2026, 10, 2, 10),
    );

    expect(steps.map((step) => step.title), [
      'Order placed',
      'Order cancelled',
    ]);
    expect(steps.every((step) => step.done), isTrue);
  });
}
