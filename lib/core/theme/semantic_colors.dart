import 'package:material_ui/material_ui.dart';

import 'app_color.dart';
import 'tokens.dart';

/// Product states that Material's universal [ColorScheme] does not describe.
///
/// Components use these roles for status, disabled presentation, selection,
/// focus and state layers. They are kept separate from commerce/provider colors.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.information,
    required this.onInformation,
    required this.informationContainer,
    required this.onInformationContainer,
    required this.disabledForeground,
    required this.disabledContainer,
    required this.focus,
    required this.selected,
    required this.pressedOverlay,
    required this.hoverOverlay,
    required this.focusOverlay,
  });

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color information;
  final Color onInformation;
  final Color informationContainer;
  final Color onInformationContainer;
  final Color disabledForeground;
  final Color disabledContainer;
  final Color focus;
  final Color selected;
  final Color pressedOverlay;
  final Color hoverOverlay;
  final Color focusOverlay;

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? information,
    Color? onInformation,
    Color? informationContainer,
    Color? onInformationContainer,
    Color? disabledForeground,
    Color? disabledContainer,
    Color? focus,
    Color? selected,
    Color? pressedOverlay,
    Color? hoverOverlay,
    Color? focusOverlay,
  }) => AppSemanticColors(
    success: success ?? this.success,
    onSuccess: onSuccess ?? this.onSuccess,
    successContainer: successContainer ?? this.successContainer,
    onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
    warning: warning ?? this.warning,
    onWarning: onWarning ?? this.onWarning,
    warningContainer: warningContainer ?? this.warningContainer,
    onWarningContainer: onWarningContainer ?? this.onWarningContainer,
    information: information ?? this.information,
    onInformation: onInformation ?? this.onInformation,
    informationContainer: informationContainer ?? this.informationContainer,
    onInformationContainer:
        onInformationContainer ?? this.onInformationContainer,
    disabledForeground: disabledForeground ?? this.disabledForeground,
    disabledContainer: disabledContainer ?? this.disabledContainer,
    focus: focus ?? this.focus,
    selected: selected ?? this.selected,
    pressedOverlay: pressedOverlay ?? this.pressedOverlay,
    hoverOverlay: hoverOverlay ?? this.hoverOverlay,
    focusOverlay: focusOverlay ?? this.focusOverlay,
  );

  @override
  AppSemanticColors lerp(covariant AppSemanticColors? other, double t) {
    if (other == null) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      onWarningContainer: Color.lerp(
        onWarningContainer,
        other.onWarningContainer,
        t,
      )!,
      information: Color.lerp(information, other.information, t)!,
      onInformation: Color.lerp(onInformation, other.onInformation, t)!,
      informationContainer: Color.lerp(
        informationContainer,
        other.informationContainer,
        t,
      )!,
      onInformationContainer: Color.lerp(
        onInformationContainer,
        other.onInformationContainer,
        t,
      )!,
      disabledForeground: Color.lerp(
        disabledForeground,
        other.disabledForeground,
        t,
      )!,
      disabledContainer: Color.lerp(
        disabledContainer,
        other.disabledContainer,
        t,
      )!,
      focus: Color.lerp(focus, other.focus, t)!,
      selected: Color.lerp(selected, other.selected, t)!,
      pressedOverlay: Color.lerp(pressedOverlay, other.pressedOverlay, t)!,
      hoverOverlay: Color.lerp(hoverOverlay, other.hoverOverlay, t)!,
      focusOverlay: Color.lerp(focusOverlay, other.focusOverlay, t)!,
    );
  }
}

/// Runtime design settings consumed by shared widgets through [ThemeData].
///
/// This keeps Modern selection out of widget-local flags while preserving the
/// Classic fallback and the published geometry presets.
@immutable
class AppThemeSettings extends ThemeExtension<AppThemeSettings> {
  const AppThemeSettings({
    required this.isModern,
    required this.spacingFactor,
    required this.radiusFactor,
  });

  final bool isModern;
  final double spacingFactor;
  final double radiusFactor;

  @override
  AppThemeSettings copyWith({
    bool? isModern,
    double? spacingFactor,
    double? radiusFactor,
  }) => AppThemeSettings(
    isModern: isModern ?? this.isModern,
    spacingFactor: spacingFactor ?? this.spacingFactor,
    radiusFactor: radiusFactor ?? this.radiusFactor,
  );

  @override
  AppThemeSettings lerp(covariant AppThemeSettings? other, double t) {
    if (other == null) return this;
    return AppThemeSettings(
      isModern: t < 0.5 ? isModern : other.isModern,
      spacingFactor: spacingFactor + (other.spacingFactor - spacingFactor) * t,
      radiusFactor: radiusFactor + (other.radiusFactor - radiusFactor) * t,
    );
  }
}

/// Semantic text and icon role with an explicit Classic fallback. Customer
/// widgets use the live M3 role in Modern while Classic retains its existing
/// centralized neutral token.
extension CustomerThemeColorRoles on BuildContext {
  bool get usesModernCustomerTheme =>
      Theme.of(this).extension<AppThemeSettings>()?.isModern ?? false;

  Color get customerPrimary {
    final theme = Theme.of(this);
    final modern = theme.extension<AppThemeSettings>()?.isModern ?? false;
    return modern ? theme.colorScheme.primary : AppColor.primaryColor;
  }

  Color get customerSecondary {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.secondary
        : AppColor.secondryColor;
  }

  Color get customerError {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.error
        : AppColor.errorColor;
  }

  Color get customerOnPrimary {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.onPrimary
        : AppColor.whiteColor;
  }

  Color get customerOnError {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.onError
        : AppColor.whiteColor;
  }

  Color get customerOnSurface {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.onSurface
        : AppColor.blackColor;
  }

  Color get customerOnPrimaryContainer {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.onPrimaryContainer
        : AppColor.primaryColorDeep;
  }

  Color get customerPrimaryContainer {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.primaryContainer
        : AppColor.whiteColor.withValues(alpha: AppOpacity.badgeSurface);
  }

  Color get customerOnPrimaryOverlay {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.onPrimaryContainer
        : AppColor.whiteColor;
  }

  Color get customerUnreadBadge {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.error
        : AppColor.unreadBadgeColor;
  }

  Color get customerSecondaryText {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.onSurfaceVariant
        : AppColor.secondryColor;
  }

  Color get customerSurface {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.surface
        : AppColor.cardSurface;
  }

  Color get customerOutlineVariant {
    final theme = Theme.of(this);
    return usesModernCustomerTheme
        ? theme.colorScheme.outlineVariant
        : AppColor.borderColor;
  }

  /// Keeps published color customization when it already meets WCAG AA and
  /// chooses the more legible neutral only when the configured pairing fails.
  Color readableForeground(Color foreground, Color background) {
    final opaqueBackground = Color.alphaBlend(
      background,
      Theme.of(this).scaffoldBackgroundColor,
    );
    final visibleForeground = Color.alphaBlend(foreground, opaqueBackground);
    if (_contrastRatio(visibleForeground, opaqueBackground) >= 4.5) {
      return foreground;
    }
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);
    return _contrastRatio(black, opaqueBackground) >=
            _contrastRatio(white, opaqueBackground)
        ? black
        : white;
  }

  Color get customerOnSurfaceVariant {
    final theme = Theme.of(this);
    final modern = theme.extension<AppThemeSettings>()?.isModern ?? false;
    return modern ? theme.colorScheme.onSurfaceVariant : AppColor.greyColor;
  }
}

double _contrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  final high = a > b ? a : b;
  final low = a > b ? b : a;
  return (high + 0.05) / (low + 0.05);
}
