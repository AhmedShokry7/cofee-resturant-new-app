import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/roles/data/models/admin_role.dart';
import 'package:admin_app/features/roles/presentation/manager/admin_role_cubit.dart';
import 'package:admin_app/features/roles/presentation/widgets/role_format.dart';
import 'package:admin_app/shared/widgets/admin_permissions_dialog.dart';

/// Loads the permission catalogue and opens the dialog that grants it to a
/// role, one permission at a time.
Future<void> showRolePermissionsDialog({
  required BuildContext context,
  required AdminRoleCubit cubit,
  required AdminRole role,
  required bool canManage,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  // The database grants the owner role every permission implicitly, so its
  // stored permission rows are informational and must never be editable.
  final editable = canManage && !role.isOwner;
  List<Map<String, dynamic>> allPermissions;
  if (editable) {
    try {
      allPermissions = await cubit.loadPermissions();
    } catch (_) {
      messenger.showAppToast(SnackBar(content: Text(S.permissionsLoadFailed)));
      return;
    }
  } else {
    allPermissions = rolePermissionEntries(role);
  }
  if (!context.mounted) return;

  await showAdminPermissionsDialog(
    context: context,
    title: S.permissionsFor(roleDisplayName(role)),
    subtitle: role.code,
    granted: role.permissions.toSet(),
    catalog: allPermissions,
    canManage: editable,
    emptyMessage: editable ? null : S.roleNoPermissions,
    onToggle: (code, granted) =>
        cubit.setRolePermission(role.id, code, granted),
  );
  if (editable) await cubit.load();
}
