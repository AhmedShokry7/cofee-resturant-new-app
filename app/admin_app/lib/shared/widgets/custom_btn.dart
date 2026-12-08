import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/admin_density_theme.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

enum BtnVariant { primary, secondary, outlined, destructive }

class CustomBtn extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final double? width;
  final double? height;
  final double? borderRadius;
  final Color? backgroundColor;
  final Color? textColor;
  final BtnVariant variant;
  final bool isLoading;
  final bool enabled;
  final Widget? leadingIcon;
  final Widget? trailingIcon;
  final LinearGradient? gradient;
  final EdgeInsets? padding;
  final TextStyle? textStyle;
  final String? loadingText;

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [AppColor.primaryColor, AppColor.primaryColor],
  );

  const CustomBtn({
    super.key,
    required this.text,
    this.onPressed,
    this.width,
    this.height,
    this.borderRadius,
    this.backgroundColor,
    this.textColor,
    this.variant = BtnVariant.primary,
    this.isLoading = false,
    this.enabled = true,
    this.leadingIcon,
    this.trailingIcon,
    this.gradient,
    this.padding,
    this.textStyle,
    this.loadingText,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = !enabled || isLoading;
    final effectiveOnPressed = isDisabled ? null : onPressed;

    final colors = Theme.of(context).colorScheme;
    final Color bgColor;
    final Color fgColor;

    switch (variant) {
      case BtnVariant.primary:
        bgColor = backgroundColor ?? colors.primary;
        fgColor = textColor ?? colors.onPrimary;
      case BtnVariant.secondary:
        bgColor = backgroundColor ?? colors.secondaryContainer;
        fgColor = textColor ?? colors.onSecondaryContainer;
      case BtnVariant.outlined:
        bgColor = backgroundColor ?? AppColor.transparent;
        fgColor = textColor ?? colors.primary;
      case BtnVariant.destructive:
        bgColor = backgroundColor ?? colors.error;
        fgColor = textColor ?? colors.onError;
    }

    final effectiveGradient = gradient;
    final radius = borderRadius ?? AppRadius.md;
    final btnHeight =
        height ??
        AdminDensityTheme.of(context).controlHeightFor(defaultTargetPlatform);
    final effectivePadding =
        padding ?? EdgeInsets.symmetric(horizontal: AppSpacing.lg);

    if (effectiveGradient != null) {
      return SizedBox(
        width: width,
        height: btnHeight,
        child: Material(
          color: AppColor.transparent,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: effectiveOnPressed,
            borderRadius: BorderRadius.circular(radius),
            child: AnimatedContainer(
              duration: AppMotion.durationFor(
                AppMotion.normal,
                reduceMotion: MediaQuery.disableAnimationsOf(context),
              ),
              curve: AppMotion.standard,
              decoration: BoxDecoration(
                gradient: isDisabled ? null : effectiveGradient,
                color: isDisabled
                    ? colors.onSurface.withValues(alpha: .12)
                    : null,
                borderRadius: BorderRadius.circular(radius),
              ),
              child: Center(
                child: _buildContent(
                  context,
                  isDisabled
                      ? colors.onSurface.withValues(alpha: .38)
                      : fgColor,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget btn = SizedBox(
      width: width,
      height: btnHeight,
      child: switch (variant) {
        BtnVariant.outlined => OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: isDisabled
                ? colors.onSurface.withValues(alpha: .38)
                : fgColor,
            side: BorderSide(
              color: isDisabled
                  ? colors.onSurface.withValues(alpha: .12)
                  : colors.outline,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
            ),
            padding: effectivePadding,
          ),
          onPressed: effectiveOnPressed,
          child: _buildContent(context, fgColor),
        ),
        _ => ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: bgColor,
            disabledBackgroundColor: colors.onSurface.withValues(alpha: .12),
            disabledForegroundColor: colors.onSurface.withValues(alpha: .38),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
            ),
            padding: effectivePadding,
            elevation: 0,
          ),
          onPressed: effectiveOnPressed,
          child: _buildContent(context, fgColor),
        ),
      },
    );

    return btn;
  }

  Widget _buildContent(BuildContext context, Color fgColor) {
    final ts =
        textStyle ??
        AppTypography.formLabel(Theme.of(context).textTheme)
            .copyWith(color: fgColor, fontWeight: AppFontWeights.semiBold);

    if (isLoading) {
      if (loadingText != null) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: AppDimensions.spinnerSize,
              height: AppDimensions.spinnerSize,
              child: CircularProgressIndicator(
                strokeWidth: AppDimensions.spinnerStroke,
                color: fgColor,
              ),
            ),
            SizedBox(width: AppSizes.px10),
            Text(loadingText!, style: ts),
          ],
        );
      }
      return SizedBox(
        width: AppDimensions.spinnerSizeLg,
        height: AppDimensions.spinnerSizeLg,
        child: CircularProgressIndicator(
          strokeWidth: AppDimensions.spinnerStroke,
          color: Theme.of(context).colorScheme.onPrimary,
        ),
        // CustomLoadingWidget()
      );
    }

    final hasLeading = leadingIcon != null;
    final hasTrailing = trailingIcon != null;

    if (!hasLeading && !hasTrailing) {
      return Text(text, style: ts);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (hasLeading) ...[leadingIcon!, SizedBox(width: AppSizes.px8)],
        Flexible(
          child: Text(text, style: ts, textAlign: TextAlign.center),
        ),
        if (hasTrailing) ...[SizedBox(width: AppSizes.px8), trailingIcon!],
      ],
    );
  }
}
