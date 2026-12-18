import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';

void main() {
  test('delivery order reads address snapshot and assignment state', () {
    final order = DeliveryOrder({
      'id': 'order-1',
      'order_number': 'C-1042',
      'delivery_status': 'out_for_delivery',
      'assignment_id': 'assignment-1',
      'address': {'label': 'Home', 'details': '12 Palm Street'},
    });

    expect(order.number, 'C-1042');
    expect(order.assigned, isTrue);
    expect(order.status, 'out_for_delivery');
    expect(order.address, 'Home, 12 Palm Street');
  });

  test('representative workload is normalized for display', () {
    final representative = DeliveryRepresentative({
      'staff_id': 'staff-1',
      'branch_id': 'branch-1',
      'availability': 'available',
      'active': true,
      'workload': 2,
      'capacity': 3,
    });

    expect(representative.workload, 2);
    expect(representative.capacity, 3);
    expect(representative.active, isTrue);
  });
}
