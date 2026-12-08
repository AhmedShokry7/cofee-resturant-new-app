import 'package:material_ui/material_ui.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/admin_density_theme.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

/// Header shared by the admin editor dialogs.
class AdminDialogHeader extends StatelessWidget {
  const AdminDialogHeader({
    super.key,
    required this.title,
    required this.onClose,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: adminRowBorderColor(theme))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.dialogTitle(theme.textTheme).copyWith(
                    color: adminHeadingColor(theme),
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.metadata(theme.textTheme)
                        .copyWith(color: adminMutedColor(theme)),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: S.close,
            onPressed: onClose,
            style: IconButton.styleFrom(
              minimumSize: Size.square(
                AdminDensityTheme.of(context).touchTargetMin,
              ),
              padding: EdgeInsets.zero,
            ),
            icon: AppIcon(
              AppIcons.cancel01,
              size: AppSizes.px20,
              color: adminMutedColor(theme),
            ),
          ),
        ],
      ),
    );
  }
}

/// Footer with the cancel/save pair shared by the admin editor dialogs.
/// A null [onSave] renders the save button disabled, for dialogs that cannot
/// submit until the form has something to act on.
class AdminDialogFooter extends StatelessWidget {
  const AdminDialogFooter({
    super.key,
    required this.saving,
    required this.onCancel,
    required this.onSave,
    required this.saveKey,
    required this.saveLabel,
    required this.savingLabel,
    this.cancelLabel,
  });

  final bool saving;
  final VoidCallback onCancel;
  final VoidCallback? onSave;
  final Key saveKey;
  final String saveLabel;
  final String savingLabel;
  final String? cancelLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          TextButton(
            onPressed: saving ? null : onCancel,
            child: Text(cancelLabel ?? S.cancel),
          ),
          FilledButton(
            key: saveKey,
            onPressed: saving ? null : onSave,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (saving) ...[
                  SizedBox(
                    width: AppSizes.px14,
                    height: AppSizes.px14,
                    child: CircularProgressIndicator(
                      strokeWidth: AppSizes.px2,
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(width: AppSizes.px8),
                ],
                Text(
                  saving ? savingLabel : saveLabel,
                  style: AppTypography.formLabel(theme.textTheme)
                      .copyWith(fontWeight: AppFontWeights.semiBold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The compact text-field decoration shared by the admin editor dialogs.
InputDecoration adminDialogFieldDecoration(
  BuildContext context, {
  required String label,
  required String hint,
  bool required = false,
}) {
  final theme = Theme.of(context);
  final border = theme.colorScheme.outlineVariant;
  final radius = BorderRadius.circular(AppRadius.md);
  return InputDecoration(
    labelText: required ? '$label *' : label,
    hintText: hint,
    counterText: '',
    isDense: true,
    labelStyle: AppTypography.formLabel(theme.textTheme)
        .copyWith(color: adminMutedColor(theme)),
    floatingLabelStyle: AppTypography.formLabel(theme.textTheme).copyWith(
      color: theme.colorScheme.primary,
      fontWeight: AppFontWeights.semiBold,
    ),
    hintStyle: AppTypography.helperText(theme.textTheme)
        .copyWith(color: adminMutedColor(theme)),
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.md,
    ),
    border: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(
        color: theme.colorScheme.primary,
        width: AppDimensions.borderFocus,
      ),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: border.withValues(alpha: .5)),
    ),
  );
}

class AdminErrorBanner extends StatelessWidget {
  const AdminErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.error.withValues(alpha: .4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(AppIcons.alert, size: AppSizes.px16, color: colors.error),
          const SizedBox(width: AppSizes.px8),
          Expanded(
            child: Text(
              message,
              style: AppTypography.errorText(Theme.of(context).textTheme)
                  .copyWith(color: colors.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}
