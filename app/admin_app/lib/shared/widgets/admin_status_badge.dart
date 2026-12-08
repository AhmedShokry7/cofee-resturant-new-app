import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/admin_semantic_colors.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

/// A small pill that names a state with its colour.
///
/// The label is always shown, so the badge never relies on colour alone, and
/// the pale background keeps it readable on both a light and a dark surface.
class AdminStatusBadge extends StatelessWidget {
  const AdminStatusBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = adminIsDark(theme);
    final semanticColors = AdminSemanticColors.of(context);
    final status = semanticColors.forLegacyColor(color);
    final foreground = status?.foreground ?? adminFlagForeground(theme, color);
    final background =
        status?.container ??
        adminFlagBackground(
          theme,
          color,
          Color.lerp(color, AppColor.whiteColor, .86)!,
        );
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: status?.border ?? color.withValues(alpha: dark ? .35 : .18),
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: foreground,
                fontSize: AppFontSizes.size9_5,
                fontWeight: AppFontWeights.semiBold,
                height: AppTextHeights.line1_5,
              ),
            ),
            const SizedBox(width: AppSizes.px6),
            Container(
              width: AppSizes.px5,
              height: AppSizes.px5,
              decoration: BoxDecoration(
                color: foreground,
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
