import 'package:admin_app/features/notifications/domain/entities/admin_notification.dart';
import 'package:admin_app/features/notifications/domain/entities/notification_json.dart';

class AdminNotificationDeliveryPage {
  const AdminNotificationDeliveryPage({this.total = 0, this.rows = const []});

  final int total;
  final List<AdminNotificationDelivery> rows;

  factory AdminNotificationDeliveryPage.fromJson(Map<String, dynamic> json) {
    final rawRows = json['rows'];
    return AdminNotificationDeliveryPage(
      total: notificationInt(json['total']),
      rows: rawRows is List
          ? rawRows
                .whereType<Map>()
                .map(
                  (row) => AdminNotificationDelivery.fromJson(
                    Map<String, dynamic>.from(row),
                  ),
                )
                .toList(growable: false)
          : const [],
    );
  }
}

class AdminNotificationDelivery {
  const AdminNotificationDelivery({
    required this.notificationId,
    required this.customer,
    required this.push,
    this.createdAt,
  });

  final String notificationId;
  final AdminNotificationCustomer customer;
  final AdminNotificationPush push;
  final DateTime? createdAt;

  factory AdminNotificationDelivery.fromJson(Map<String, dynamic> json) {
    final customer = notificationMap(json['customer']);
    final push = notificationMap(json['push']);
    return AdminNotificationDelivery(
      notificationId: notificationText(json['notification_id']) ?? '',
      createdAt: notificationDate(json['created_at']),
      customer: customer == null
          ? const AdminNotificationCustomer(id: '')
          : AdminNotificationCustomer.fromJson(customer),
      push: push == null
          ? const AdminNotificationPush(state: AdminNotificationPushState.none)
          : AdminNotificationPush.fromJson(push),
    );
  }
}
