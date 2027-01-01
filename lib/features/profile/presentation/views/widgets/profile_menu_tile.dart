import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/utils/direction_aware_icons.dart';
import 'package:new_coffee/shared/widgets/app_icon.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class ProfileMenuTile extends StatelessWidget {
  const ProfileMenuTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.opensPage = true,
    this.showDivider = true,
    this.iconColor,
    this.labelColor,
    this.trailing,
  });

  final IconData icon;
  final String label;

  /// Secondary line under [label], e.g. the currently selected value.
  final String? subtitle;
  final VoidCallback onTap;

  /// True when the tap pushes a screen, false when it opens a sheet or a
  /// dialog. The chevron means "there is a page behind this", so it must not
  /// promise one for a control that closes again on the same screen.
  final bool opensPage;
  final bool showDivider;
  final Color? iconColor;
  final Color? labelColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final resolvedIconColor =
        iconColor ??
        (AppColor.isDarkMode
            ? AppColor.textPrimary
            : AppColor.primaryColorDeep);
    return Column(
      children: [
        Semantics(
          button: true,
          // The label is announced once, from here, so the row's own text is
          // kept out of the reading and a screen reader says the destination
          // and "button" rather than the glyph and the chevron.
          label: subtitle == null ? label : '$label. ${subtitle!}',
          child: Material(
            color: AppColor.transparent,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppDimensions.tapTargetMin,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: AppSizes.px42,
                        height: AppSizes.px42,
                        decoration: BoxDecoration(
                          color:
                              iconColor?.withValues(alpha: 0.1) ??
                              AppColor.primarySoft,
                          borderRadius: BorderRadius.circular(AppRadius.r14),
                          border: Border.all(
                            color:
                                iconColor?.withValues(alpha: 0.18) ??
                                AppColor.primaryRing.withAlpha(45),
                          ),
                        ),
                        child: Center(
                          child: AppIcon(
                            icon,
                            size: AppIconSize.xl,
                            color: resolvedIconColor,
                          ),
                        ),
                      ),
                      SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ExcludeSemantics(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppFonts.semiBold14(context)
                                    .copyWith(color: labelColor),
                              ),
                            ),
                            if (subtitle != null) ...[
                              SizedBox(height: AppSpacing.xxs),
                              ExcludeSemantics(
                                child: Text(
                                  subtitle!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppFonts.regular12(context)
                                      .copyWith(color: AppColor.textSecondary),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (trailing != null) ...[
                        SizedBox(width: AppSpacing.sm),
                        trailing!,
                      ] else if (opensPage) ...[
                        SizedBox(width: AppSpacing.sm),
                        ExcludeSemantics(
                          child: Container(
                            width: AppSizes.px28,
                            height: AppSizes.px28,
                            decoration: BoxDecoration(
                              color: AppColor.lightGreyColor,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: AppIcon(
                                DirectionAwareIcons.forward(context),
                                muted: true,
                                size: AppSizes.px16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (showDivider)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: AppSpacing.lg + AppSizes.px42 + AppSpacing.md,
              end: AppSpacing.lg,
            ),
            child: const Divider(height: AppSizes.px1),
          ),
      ],
    );
  }
}
