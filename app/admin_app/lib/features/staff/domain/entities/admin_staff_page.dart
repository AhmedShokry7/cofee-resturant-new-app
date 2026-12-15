import 'package:admin_app/features/staff/data/models/admin_staff.dart';

class AdminStaffPage {
  const AdminStaffPage({
    this.rows = const <AdminStaffMember>[],
    this.total = 0,
    this.activeCount = 0,
    this.invitedCount = 0,
    this.suspendedCount = 0,
  });

  final List<AdminStaffMember> rows;
  final int total;
  final int activeCount;
  final int invitedCount;
  final int suspendedCount;

  factory AdminStaffPage.fromJson(Map<String, dynamic> json) {
    final metrics = json['metrics'] is Map
        ? Map<String, dynamic>.from(json['metrics'] as Map)
        : const <String, dynamic>{};
    return AdminStaffPage(
      rows: (json['rows'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (row) => AdminStaffMember.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false),
      total: (json['total'] as num?)?.toInt() ?? 0,
      activeCount: (metrics['active'] as num?)?.toInt() ?? 0,
      invitedCount: (metrics['invited'] as num?)?.toInt() ?? 0,
      suspendedCount: (metrics['suspended'] as num?)?.toInt() ?? 0,
    );
  }
}
