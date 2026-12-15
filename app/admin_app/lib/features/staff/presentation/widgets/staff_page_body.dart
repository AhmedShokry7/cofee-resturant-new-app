import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/staff/data/models/admin_staff.dart';
import 'package:admin_app/features/staff/presentation/models/staff_filter.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_directory.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_metrics_cards.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/custom_btn.dart';

/// The header, the metrics and the directory of the staff page.
class StaffPageBody extends StatelessWidget {
  const StaffPageBody({
    super.key,
    required this.staff,
    required this.search,
    required this.onSearchChanged,
    required this.canManagePermissions,
    required this.onManage,
    required this.onEdit,
    required this.onRemove,
    this.canReadEmployeeFiles = false,
    this.onEmployeeFile,
    required this.onInvite,
    required this.onShowInvitations,
    this.errorMessage,
    this.onRefresh,
    this.onAccountDeletionRequests,
    this.total,
    this.page = 0,
    this.filter = StaffFilter.all,
    this.onFilterChanged,
    this.onPageChanged,
    this.activeCount,
    this.invitedCount,
    this.suspendedCount,
  });

  final List<AdminStaffMember> staff;
  final String search;
  final ValueChanged<String> onSearchChanged;
  final int? total;
  final int page;
  final StaffFilter filter;
  final ValueChanged<StaffFilter>? onFilterChanged;
  final ValueChanged<int>? onPageChanged;
  final int? activeCount;
  final int? invitedCount;
  final int? suspendedCount;
  final bool canManagePermissions;
  final ValueChanged<AdminStaffMember> onManage;
  final ValueChanged<AdminStaffMember> onEdit;
  final ValueChanged<AdminStaffMember> onRemove;
  final bool canReadEmployeeFiles;
  final ValueChanged<AdminStaffMember>? onEmployeeFile;
  final VoidCallback onInvite;
  final VoidCallback onShowInvitations;
  final String? errorMessage;
  final VoidCallback? onRefresh;
  final VoidCallback? onAccountDeletionRequests;

  static TextStyle _compactButtonTextStyle(Color color) => TextStyle(
    color: color,
    fontSize: AppFontSizes.size11,
    fontWeight: AppFontWeights.semiBold,
    height: AppTextHeights.line1_5,
  );

  @override
  Widget build(BuildContext context) {
    return AdminPageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: S.staffLabel,
            subtitle: S.staffDescription,
            actions: [
              CustomBtn(
                text: S.staffInvitations,
                onPressed: onShowInvitations,
                leadingIcon: const Icon(AppIcons.email, size: 16),
                height: AppSizes.px34,
                borderRadius: AppRadius.md,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                textStyle: _compactButtonTextStyle(AppColor.whiteColor),
                backgroundColor: AppColor.primaryColor,
                textColor: AppColor.whiteColor,
              ),
              if (canManagePermissions)
                CustomBtn(
                  text: S.accountDeletionRequests,
                  onPressed: onAccountDeletionRequests,
                  leadingIcon: const Icon(AppIcons.delete02, size: 16),
                  height: AppSizes.px34,
                  borderRadius: AppRadius.md,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  textStyle: _compactButtonTextStyle(AppColor.adminHeading),
                  backgroundColor: AppColor.adminAccentSurface,
                  textColor: AppColor.adminHeading,
                ),
              if (canManagePermissions)
                AdminCreateButton(
                  label: S.inviteStaff,
                  onPressed: onInvite,
                  icon: AppIcons.userAdd01,
                ),
            ],
          ),
          if (errorMessage != null)
            AdminInlineError(message: errorMessage!, onRetry: onRefresh),
          const SizedBox(height: AppSizes.px8),
          StaffMetricsCards(
            staff: staff,
            total: total ?? staff.length,
            activeCount:
                activeCount ?? staff.where((m) => m.status == 'active').length,
            invitedCount:
                invitedCount ??
                staff.where((m) => m.status == 'invited').length,
            suspendedCount:
                suspendedCount ??
                staff.where((m) => m.status == 'suspended').length,
          ),
          const SizedBox(height: AppSizes.px16),
          Expanded(
            child: StaffDirectory(
              staff: staff,
              search: search,
              onSearchChanged: onSearchChanged,
              total: total ?? staff.length,
              page: page,
              filter: filter,
              onFilterChanged: onFilterChanged ?? (_) {},
              onPageChanged: onPageChanged ?? (_) {},
              canManagePermissions: canManagePermissions,
              canReadEmployeeFiles: canReadEmployeeFiles,
              onRemove: onRemove,
              onManage: onManage,
              onEdit: onEdit,
              onEmployeeFile: onEmployeeFile,
            ),
          ),
        ],
      ),
    );
  }
}
