import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';

class AdminCustomerPage {
  const AdminCustomerPage({
    this.rows = const <AdminCustomer>[],
    this.total = 0,
  });

  final List<AdminCustomer> rows;
  final int total;

  factory AdminCustomerPage.fromJson(Map<String, dynamic> json) =>
      AdminCustomerPage(
        rows: (json['rows'] as List? ?? const [])
            .whereType<Map>()
            .map(
              (row) => AdminCustomer.fromJson(Map<String, dynamic>.from(row)),
            )
            .toList(growable: false),
        total: (json['total'] as num?)?.toInt() ?? 0,
      );
}
