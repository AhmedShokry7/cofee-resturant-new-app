import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/admin_density_theme.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';

/// The compact search box shared by the admin directories.
class AdminSearchField extends StatelessWidget {
  const AdminSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.hintText,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final density = AdminDensityTheme.of(context);
    final muted = colors.onSurfaceVariant;
    final targetExtent = density.touchTargetMin;
    final radius = BorderRadius.circular(AppRadius.md);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => SizedBox(
        height: density.fieldHeightFor(defaultTargetPlatform),
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: theme.textTheme.bodyMedium?.copyWith(color: muted),
            prefixIcon: AppIcon(
              AppIcons.search01,
              size: AppSizes.px16,
              color: muted,
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: AppDimensions.searchPrefixWidth,
              minHeight: AppDimensions.searchPrefixWidth,
            ),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    tooltip: S.clearSearch,
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                    constraints: BoxConstraints.tightFor(
                      width: targetExtent,
                      height: targetExtent,
                    ),
                    padding: EdgeInsets.zero,
                    icon: AppIcon(
                      AppIcons.cancel01,
                      size: AppSizes.px16,
                      color: muted,
                    ),
                  ),
            suffixIconConstraints: BoxConstraints(
              minWidth: targetExtent,
              minHeight: targetExtent,
            ),
            isDense: true,
            filled: true,
            fillColor: colors.surfaceContainerHighest,
            border: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(color: colors.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(color: colors.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(
                color: colors.primary,
                width: AppDimensions.borderFocus,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminToolbarButton extends StatelessWidget {
  const AdminToolbarButton({
    super.key,
    required this.label,
    this.icon,
    this.iconWidget,
    this.onPressed,
    this.busy = false,
    this.active = false,
  }) : assert(icon != null || iconWidget != null);

  final String label;

  /// The font icon of the action, tinted with the button text.
  final IconData? icon;

  /// A drawn mark that replaces [icon] where a font glyph cannot show,
  /// such as the colored Excel workbook.
  final Widget? iconWidget;
  final VoidCallback? onPressed;
  final bool busy;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final density = AdminDensityTheme.of(context);
    return Opacity(
      opacity: onPressed == null && !busy && !active ? .5 : 1,
      child: Material(
        color: AppColor.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: busy ? null : onPressed,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: density.controlHeightFor(defaultTargetPlatform),
            ),
            child: AdminToolbarSurface(
              label: label,
              icon: icon,
              iconWidget: iconWidget,
              busy: busy,
              active: active,
            ),
          ),
        ),
      ),
    );
  }
}

class AdminToolbarIcon extends StatelessWidget {
  const AdminToolbarIcon({super.key, required this.icon, this.active = false});

  final IconData icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final density = AdminDensityTheme.of(context);
    final foreground = _foreground(theme, active);
    return Container(
      width: density.iconButtonExtentFor(defaultTargetPlatform),
      height: density.iconButtonExtentFor(defaultTargetPlatform),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _background(theme, active),
        border: Border.all(
          color: active
              ? theme.colorScheme.primary.withValues(alpha: .45)
              : theme.colorScheme.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: AppIcon(icon, size: AppSizes.px16, color: foreground),
    );
  }
}

class AdminToolbarSurface extends StatelessWidget {
  const AdminToolbarSurface({
    super.key,
    required this.label,
    this.icon,
    this.iconWidget,
    this.active = false,
    this.busy = false,
  }) : assert(icon != null || iconWidget != null);

  final String label;

  /// The font icon of the action, tinted with the surface text.
  final IconData? icon;

  /// A drawn mark that replaces [icon], such as the colored Excel workbook.
  final Widget? iconWidget;
  final bool active;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = _foreground(theme, active);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: _background(theme, active),
        border: Border.all(
          color: active
              ? theme.colorScheme.primary.withValues(alpha: .45)
              : theme.colorScheme.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.navigationLabel(
              theme.textTheme,
            ).copyWith(color: foreground, fontWeight: AppFontWeights.semiBold),
          ),
          const SizedBox(width: AppSizes.px10),
          if (busy)
            SizedBox(
              width: AppSizes.px16,
              height: AppSizes.px16,
              child: CircularProgressIndicator(
                strokeWidth: AppSizes.px2,
                color: foreground,
              ),
            )
          else
            iconWidget ??
                AppIcon(icon!, size: AppSizes.px16, color: foreground),
        ],
      ),
    );
  }
}

Color _foreground(ThemeData theme, bool active) =>
    active ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant;

Color _background(ThemeData theme, bool active) {
  if (!active) return theme.colorScheme.surface;
  return theme.colorScheme.primaryContainer;
}
