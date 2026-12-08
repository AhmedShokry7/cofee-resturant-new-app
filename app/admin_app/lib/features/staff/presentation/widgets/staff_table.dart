import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/staff/data/models/admin_staff.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_avatar.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_format.dart';
import 'package:admin_app/features/hr/presentation/strings/hr_employee_strings.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

class StaffTable extends StatelessWidget {
  const StaffTable({
    super.key,
    required this.staff,
    required this.canManagePermissions,
    required this.onManage,
    required this.onEdit,
    required this.onRemove,
    this.canReadEmployeeFiles = false,
    this.onEmployeeFile,
  });

  final List<AdminStaffMember> staff;
  final bool canManagePermissions;
  final ValueChanged<AdminStaffMember> onManage;
  final ValueChanged<AdminStaffMember> onEdit;
  final ValueChanged<AdminStaffMember> onRemove;
  final bool canReadEmployeeFiles;
  final ValueChanged<AdminStaffMember>? onEmployeeFile;

  static const _baseActionWidth = 108.0;
  static const _employeeActionWidth = 140.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = math
          .min(math.max(constraints.maxWidth, 980), 1600)
          .toDouble();
      final actionWidth = canReadEmployeeFiles
          ? _employeeActionWidth
          : _baseActionWidth;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: width,
          child: SingleChildScrollView(
            child: Column(
              children: [
                _Header(actionWidth: actionWidth),
                for (final member in staff)
                  _Row(
                    member: member,
                    canManagePermissions: canManagePermissions,
                    onManage: () => onManage(member),
                    onEdit: () => onEdit(member),
                    onRemove: () => onRemove(member),
                    canReadEmployeeFiles: canReadEmployeeFiles,
                    actionWidth: actionWidth,
                    onEmployeeFile: onEmployeeFile == null
                        ? null
                        : () => onEmployeeFile!(member),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.actionWidth});

  final double actionWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = adminIsDark(theme);
    return Container(
      height: AppSizes.px38,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        border: Border.all(
          color: dark ? AppColor.darkBorder : AppColor.adminTableBorder,
        ),
      ),
      child: Row(
        children: [
          Expanded(flex: 5, child: _cell(S.staffMemberColumn, theme)),
          Expanded(flex: 3, child: _cell(S.role, theme)),
          Expanded(flex: 2, child: _cell(S.rolesTablePermissions, theme)),
          Expanded(flex: 2, child: _cell(S.status, theme)),
          Expanded(flex: 2, child: _cell(S.staffJoined, theme)),
          SizedBox(width: actionWidth),
        ],
      ),
    );
  }

  Widget _cell(String label, ThemeData theme) => Text(
    label,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: adminMutedColor(theme),
      fontSize: AppFontSizes.size10,
      fontWeight: AppFontWeights.medium,
      height: AppTextHeights.line1_5,
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.member,
    required this.canManagePermissions,
    required this.onManage,
    required this.onEdit,
    required this.onRemove,
    required this.canReadEmployeeFiles,
    required this.actionWidth,
    this.onEmployeeFile,
  });

  final AdminStaffMember member;
  final bool canManagePermissions;
  final VoidCallback onManage;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final bool canReadEmployeeFiles;
  final double actionWidth;
  final VoidCallback? onEmployeeFile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = adminIsDark(theme);
    final body = adminBodyColor(theme);
    final subtle = adminSubtleColor(theme);
    final date = dark ? AppColor.darkTextSecondary : AppColor.adminDate;
    final status = StaffStatusView.of(member.status);
    final contact = staffContactLine(member);
    final roles = staffRolesText(member);

    return Material(
      color: AppColor.transparent,
      child: InkWell(
        onTap: onManage,
        child: Container(
          height: AppSizes.px58,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: adminRowBorderColor(theme)),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: Row(
                  children: [
                    StaffAvatar(member: member),
                    const SizedBox(width: AppSizes.px10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            staffDisplayName(member),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: body,
                              fontSize: AppFontSizes.size11,
                              fontWeight: AppFontWeights.bold,
                              height: AppTextHeights.line1_5,
                            ),
                          ),
                          if (contact != null)
                            Text(
                              contact,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: subtle,
                                fontSize: AppFontSizes.size9,
                                height: AppTextHeights.line1_5,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  roles,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: body,
                    fontSize: AppFontSizes.size10_5,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  staffPermissionsCount(member),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: subtle,
                    fontSize: AppFontSizes.size10_5,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AdminStatusBadge(
                    label: status.label,
                    color: status.color,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  staffJoined(member),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: date,
                    fontSize: AppFontSizes.size10_5,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              SizedBox(
                width: actionWidth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (canManagePermissions)
                      StaffEditAction(onPressed: onEdit),
                    if (canManagePermissions)
                      StaffRemoveAction(onPressed: onRemove),
                    if (canReadEmployeeFiles && onEmployeeFile != null)
                      HrEmployeeFileAction(onPressed: onEmployeeFile!),
                    StaffPermissionAction(
                      canManage: canManagePermissions,
                      onPressed: onManage,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HrEmployeeFileAction extends StatelessWidget {
  const HrEmployeeFileAction({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: HrEmployeeStrings.fileAction,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      fixedSize: const Size(30, 30),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    ),
    icon: const AppIcon(AppIcons.folder01, size: AppSizes.px16),
  );
}

class StaffPermissionAction extends StatelessWidget {
  const StaffPermissionAction({
    super.key,
    required this.canManage,
    required this.onPressed,
  });

  final bool canManage;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = adminIsDark(theme)
        ? AppColor.secondaryColor
        : AppColor.adminAccent;
    return IconButton(
      tooltip: canManage ? S.staffManagePermissions : S.staffViewPermissions,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size(30, 30),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
      ),
      icon: AppIcon(
        canManage ? AppIcons.userSettings01 : AppIcons.eyeIcon,
        size: AppSizes.px16,
        color: canManage ? accent : adminMutedColor(theme),
      ),
    );
  }
}

/// يفتح بطاقة الموظف لتعديل الاسم والبريد والحالة والصورة.
class StaffEditAction extends StatelessWidget {
  const StaffEditAction({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = adminIsDark(theme)
        ? AppColor.secondaryColor
        : AppColor.adminAccent;
    return IconButton(
      tooltip: S.editStaffTitle,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size(30, 30),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
      ),
      icon: AppIcon(AppIcons.edit01, size: AppSizes.px16, color: accent),
    );
  }
}

class StaffRemoveAction extends StatelessWidget {
  const StaffRemoveAction({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: S.staffRemove,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      fixedSize: const Size(30, 30),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      foregroundColor: Theme.of(context).colorScheme.error,
    ),
    icon: const AppIcon(AppIcons.delete01, size: AppSizes.px16),
  );
}
