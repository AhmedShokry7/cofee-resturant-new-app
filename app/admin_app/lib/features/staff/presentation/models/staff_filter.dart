import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/locale/permission_catalog.dart';
import 'package:admin_app/core/utils/role_name.dart';
import 'package:admin_app/features/staff/data/models/admin_staff.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_format.dart';

enum StaffFilter { all, active, invited, suspended }

extension StaffFilterView on StaffFilter {
  String get label => switch (this) {
    StaffFilter.all => S.staffFilterAll,
    StaffFilter.active => S.staffFilterActive,
    StaffFilter.invited => S.staffFilterInvited,
    StaffFilter.suspended => S.staffFilterSuspended,
  };

  bool matches(AdminStaffMember member) => switch (this) {
    StaffFilter.all => true,
    StaffFilter.active => member.status == 'active',
    StaffFilter.invited => member.status == 'invited',
    StaffFilter.suspended => member.status == 'suspended',
  };
}

/// The staff members whose name, email, role, permission or status holds
/// [search], and who belong to [filter].
List<AdminStaffMember> filterStaff(
  List<AdminStaffMember> staff, {
  String search = '',
  StaffFilter filter = StaffFilter.all,
}) {
  final query = search.trim().toLowerCase();
  final isArabic = AppLocale.instance.isArabic;
  return staff
      .where((member) {
        if (!filter.matches(member)) return false;
        if (query.isEmpty) return true;
        final text = <String>[
          member.fullName ?? '',
          member.email ?? '',
          ...member.roles.map((role) => role.roleCode),
          ...member.roles.map((role) => roleName(role.roleCode)),
          ...member.permissions,
          ...member.permissions.map(
            (code) => permissionName(code, isArabic: isArabic),
          ),
          StaffStatusView.of(member.status).label,
        ].join(' ').toLowerCase();
        return text.contains(query);
      })
      .toList(growable: false);
}

class StaffSearchAliases {
  const StaffSearchAliases({
    this.roleCodes = const [],
    this.permissionCodes = const [],
    this.statusCodes = const [],
  });

  final List<String> roleCodes;
  final List<String> permissionCodes;
  final List<String> statusCodes;
}

StaffSearchAliases staffSearchAliases(String query) {
  final term = query.trim().toLowerCase();
  if (term.isEmpty) return const StaffSearchAliases();
  const roleCodes = ['owner', 'manager', 'branch_manager', 'staff', 'cashier'];
  final isArabic = AppLocale.instance.isArabic;
  final permissionCodes = (isArabic ? kPermissionNameAr : kPermissionNameEn)
      .entries
      .where((entry) => entry.value.toLowerCase().contains(term))
      .map((entry) => entry.key)
      .toList(growable: false);
  return StaffSearchAliases(
    roleCodes: roleCodes
        .where((code) => roleName(code).toLowerCase().contains(term))
        .toList(growable: false),
    permissionCodes: permissionCodes,
    statusCodes: const ['active', 'invited', 'suspended']
        .where(
          (code) => StaffStatusView.of(code).label.toLowerCase().contains(term),
        )
        .toList(growable: false),
  );
}
