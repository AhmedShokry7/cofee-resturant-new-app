import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app_color.dart';
import 'motion_tokens.dart';
import 'tokens.dart';
import 'typography.dart';
import 'semantic_colors.dart';

import 'package:new_coffee/features/design/data/model/published_design.dart';

import 'package:new_coffee/features/design/data/model/published_design.dart';

/// The theme: the single place a colour role, a radius, a control height or a
/// text style is decided, so a page never restates any of them.
///
/// One family serves both languages ([AppFontFamily.primary]) and one radius
/// scale serves every shape ([AppRadius] through [AppDimensions]). Anything a
/// component needs that is not here is added here first, never locally.
class ThemeClass {
  ThemeClass._();

  static WidgetStateProperty<Color?> _stateLayer(Color color) =>
      WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return color.withValues(alpha: AppOpacity.pressedState);
        }
        if (states.contains(WidgetState.focused)) {
          return color.withValues(alpha: AppOpacity.focusedState);
        }
        if (states.contains(WidgetState.hovered)) {
          return color.withValues(alpha: AppOpacity.hoverState);
        }
        return null;
      });

  static ColorScheme _colorScheme({required Brightness brightness}) {
    final dark = brightness == Brightness.dark;
    final surface = dark ? AppColor.darkSurface : AppColor.cardSurface;
    final secondaryContainer = Color.lerp(
      surface,
      AppColor.secondryColor,
      dark ? 0.30 : 0.12,
    )!;
    final tertiaryContainer = Color.lerp(
      surface,
      AppColor.successColor,
      dark ? 0.30 : 0.12,
    )!;
    final errorContainer = Color.lerp(
      surface,
      AppColor.errorColor,
      dark ? 0.30 : 0.10,
    )!;

    return ColorScheme.fromSeed(
      seedColor: AppColor.primaryColor,
      brightness: brightness,
    ).copyWith(
      primary: AppColor.primaryColor,
      onPrimary: dark ? AppColor.darkText : AppColor.whiteColor,
      primaryContainer: dark
          ? Color.lerp(AppColor.darkSurface, AppColor.primaryColor, 0.28)
          : AppColor.primarySoft,
      onPrimaryContainer: dark ? AppColor.darkText : AppColor.primaryColorDeep,
      secondary: AppColor.secondryColor,
      onSecondary: AppColor.secondryColor.computeLuminance() > 0.179
          ? (dark ? AppColor.textPrimary : AppColor.textPrimary)
          : (dark ? AppColor.darkText : AppColor.whiteColor),
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: dark
          ? AppColor.darkText
          : Color.lerp(AppColor.secondryColor, AppColor.blackDefault, 0.35)!,
      tertiary: AppColor.successColorDeep,
      onTertiary: AppColor.whiteColor,
      tertiaryContainer: tertiaryContainer,
      onTertiaryContainer: dark ? AppColor.darkText : AppColor.successColorDeep,
      error: AppColor.errorColor,
      onError: AppColor.whiteColor,
      errorContainer: errorContainer,
      onErrorContainer: dark ? AppColor.darkText : AppColor.errorColorDeep,
      surface: surface,
      onSurface: dark ? AppColor.darkText : AppColor.textPrimary,
      surfaceDim: dark ? AppColor.darkSurfaceDim : AppColor.lightSurfaceDim,
      surfaceBright: dark ? AppColor.darkSurfaceBright : AppColor.whiteColor,
      surfaceContainerLowest: dark
          ? AppColor.darkSurfaceContainerLowest
          : AppColor.whiteColor,
      surfaceContainerLow: dark
          ? AppColor.darkSurfaceContainerLow
          : AppColor.lightSurfaceContainerLow,
      surfaceContainer: dark
          ? AppColor.darkSurface
          : AppColor.lightSurfaceContainer,
      surfaceContainerHigh: dark
          ? AppColor.darkSurfaceContainerHigh
          : AppColor.lightSurfaceContainerHigh,
      surfaceContainerHighest: dark
          ? AppColor.darkSurfaceContainerHighest
          : AppColor.lightGreyColor,
      onSurfaceVariant: dark
          ? AppColor.darkTextSecondary
          : AppColor.textSecondary,
      outline: dark ? AppColor.darkTextSecondary : AppColor.textSecondary,
      outlineVariant: dark ? AppColor.darkBorder : AppColor.borderColor,
      shadow: AppColor.blackDefault,
      scrim: AppColor.scrimColor,
      inverseSurface: dark
          ? AppColor.darkInverseSurface
          : AppColor.lightInverseSurface,
      onInverseSurface: dark
          ? AppColor.lightInverseSurface
          : AppColor.whiteColor,
      inversePrimary: AppColor.primaryColor,
      surfaceTint: AppColor.primaryColor,
    );
  }

  static AppSemanticColors _semanticColors({required bool dark}) =>
      AppSemanticColors(
        success: dark ? AppColor.successColor : AppColor.successColorDeep,
        onSuccess: dark ? AppColor.onSuccessDark : AppColor.whiteColor,
        successContainer: dark
            ? AppColor.successContainerDark
            : AppColor.successContainerLight,
        onSuccessContainer: dark
            ? AppColor.onSuccessContainerDark
            : AppColor.onSuccessContainerLight,
        warning: dark ? AppColor.warningColorDark : AppColor.warningColor,
        onWarning: dark ? AppColor.onWarningDark : AppColor.onWarningLight,
        warningContainer: dark
            ? AppColor.warningContainerDark
            : AppColor.warningContainerLight,
        onWarningContainer: dark
            ? AppColor.onWarningContainerDark
            : AppColor.onWarningContainerLight,
        information: dark
            ? AppColor.informationColorDark
            : AppColor.informationColor,
        onInformation: dark
            ? AppColor.onInformationDark
            : AppColor.onInformationLight,
        informationContainer: dark
            ? AppColor.informationContainerDark
            : AppColor.informationContainerLight,
        onInformationContainer: dark
            ? AppColor.onInformationContainerDark
            : AppColor.onInformationContainerLight,
        disabledForeground: dark
            ? AppColor.disabledForegroundDark
            : AppColor.disabledForegroundLight,
        disabledContainer: dark
            ? AppColor.disabledContainerDark
            : AppColor.disabledContainerLight,
        focus: dark ? AppColor.focusColorDark : AppColor.primaryColorDeep,
        selected: dark
            ? AppColor.primaryColor.withValues(alpha: 0.24)
            : AppColor.primarySoft,
        pressedOverlay: AppColor.primaryColor.withValues(
          alpha: AppOpacity.pressedState,
        ),
        hoverOverlay: AppColor.primaryColor.withValues(
          alpha: AppOpacity.hoverState,
        ),
        focusOverlay: AppColor.primaryColor.withValues(
          alpha: AppOpacity.focusedState,
        ),
      );

  static double _scaledRadius(double base, double factor) => base * factor;

  static ThemeData light({
    DesignRadiusScale radiusScale = DesignRadiusScale.defaultScale,
    DesignSpacingScale spacingScale = DesignSpacingScale.balanced,
    DesignPreset preset = DesignPreset.classic,
  }) {
    final modern = preset == DesignPreset.modern;
    final radiusFactor = radiusScale.factor;
    final spacingFactor = spacingScale.factor;
    final onSurface = AppColor.textPrimary;

    final colorScheme = _colorScheme(brightness: Brightness.light);
    final semanticColors = _semanticColors(dark: false);

    final textTheme = modern
        ? buildMaterial3TextTheme(onSurface)
        : buildTextTheme(onSurface);

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        _scaledRadius(AppDimensions.controlRadius, radiusFactor),
      ),
    );
    final controlPadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.lg * spacingFactor,
      vertical: AppSpacing.md * spacingFactor,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      extensions: [
        semanticColors,
        AppThemeSettings(
          isModern: modern,
          spacingFactor: spacingFactor,
          radiusFactor: radiusFactor,
        ),
      ],
      fontFamily: AppFontFamily.primary,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColor.background,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColor.background,
        foregroundColor: onSurface,
        surfaceTintColor: AppColor.transparent,
        elevation: AppElevation.flat,
        scrolledUnderElevation: modern ? AppElevation.raised : 0,
        centerTitle: !modern,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(
          size: AppIconSize.xl,
          color: AppColor.textPrimary,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColor.borderColor,
        thickness: AppSizes.px1,
        space: AppSizes.px1,
      ),
      iconTheme: IconThemeData(color: AppColor.greyColor, size: AppIconSize.xl),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: colorScheme.onSurfaceVariant,
          minimumSize: Size.square(AppDimensions.tapTargetMin),
          padding: const EdgeInsets.all(AppSpacing.sm),
          shape: RoundedRectangleBorder(
            borderRadius: controlShape.borderRadius,
          ),
        ).copyWith(overlayColor: _stateLayer(colorScheme.onSurfaceVariant)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColor.primaryColor,
          foregroundColor: AppColor.whiteColor,
          disabledBackgroundColor: modern
              ? semanticColors.disabledContainer
              : AppColor.lightGreyColor,
          disabledForegroundColor: modern
              ? semanticColors.disabledForeground
              : AppColor.greyColor,
          elevation: AppElevation.flat,
          minimumSize: Size(0, modern ? 54 : AppDimensions.buttonHeight),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: controlShape,
        ).copyWith(overlayColor: _stateLayer(colorScheme.onPrimary)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColor.primaryColor,
          foregroundColor: AppColor.whiteColor,
          disabledBackgroundColor: modern
              ? semanticColors.disabledContainer
              : AppColor.lightGreyColor,
          disabledForegroundColor: modern
              ? semanticColors.disabledForeground
              : AppColor.greyColor,
          minimumSize: Size(0, modern ? 54 : AppDimensions.buttonHeight),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: controlShape,
        ).copyWith(overlayColor: _stateLayer(colorScheme.onPrimary)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColor.transparent,
          foregroundColor: AppColor.primaryColor,
          minimumSize: const Size(0, AppDimensions.buttonHeight),
          side: BorderSide(color: AppColor.primaryColor),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: controlShape,
        ).copyWith(overlayColor: _stateLayer(colorScheme.primary)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColor.primaryColor,
          textStyle: textTheme.labelLarge,
        ).copyWith(overlayColor: _stateLayer(colorScheme.primary)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: modern
            ? colorScheme.surfaceContainerLow
            : AppColor.lightGreyColor,
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        contentPadding: controlPadding,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: semanticColors.focus),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: const BorderSide(color: AppColor.errorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: const BorderSide(color: AppColor.errorColor),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColor.cardSurface,
        surfaceTintColor: AppColor.transparent,
        elevation: modern ? AppElevation.raised : AppElevation.flat,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.cardRadius, radiusFactor),
          ),
          side: BorderSide(
            color: modern ? colorScheme.outlineVariant : AppColor.borderColor,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColor.cardSurface,
        surfaceTintColor: AppColor.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.cardRadius, radiusFactor),
          ),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      // A sheet is the app's heaviest floating surface: rounder than a card and
      // clipped to the top corners only, which is what Material 3 draws.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColor.cardSurface,
        surfaceTintColor: AppColor.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(_scaledRadius(AppRadius.r24, radiusFactor)),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColor.lightGreyColor,
        selectedColor: semanticColors.selected,
        side: BorderSide(color: colorScheme.outlineVariant),
        labelStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(
              _scaledRadius(AppDimensions.badgeRadius, radiusFactor),
            ),
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(
          horizontal: AppSpacing.lg * spacingFactor,
        ),
        iconColor: AppColor.greyColor,
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: modern ? AppSizes.px80 : null,
        elevation: AppElevation.flat,
        backgroundColor: modern ? colorScheme.surface : null,
        indicatorColor: modern ? semanticColors.selected : null,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return (selected ? textTheme.labelMedium : textTheme.bodySmall)
              ?.copyWith(
                color: selected
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
              );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        minWidth: modern ? AppSizes.px80 : null,
        labelType: NavigationRailLabelType.all,
        backgroundColor: modern ? colorScheme.surface : null,
        indicatorColor: modern ? semanticColors.selected : null,
        selectedIconTheme: IconThemeData(color: colorScheme.onSurface),
        unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
        selectedLabelTextStyle: textTheme.labelMedium,
        unselectedLabelTextStyle: textTheme.bodySmall,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: colorScheme.primary,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        labelStyle: textTheme.labelLarge,
        unselectedLabelStyle: textTheme.labelLarge,
        indicatorColor: colorScheme.primary,
        dividerColor: colorScheme.outlineVariant,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: modern
            ? colorScheme.primaryContainer
            : AppColor.primaryColor,
        foregroundColor: modern
            ? colorScheme.onPrimaryContainer
            : AppColor.whiteColor,
        elevation: AppElevation.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppRadius.r16, radiusFactor),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: modern ? colorScheme.surfaceContainer : AppColor.cardSurface,
        surfaceTintColor: AppColor.transparent,
        textStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.cardRadius, radiusFactor),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 500),
        showDuration: MotionTokens.messageHold,
        textStyle: textTheme.labelSmall?.copyWith(color: colorScheme.onSurface),
        decoration: BoxDecoration(
          color: modern
              ? colorScheme.surfaceContainerHighest
              : AppColor.cardSurface,
          borderRadius: BorderRadius.circular(AppRadius.r4),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: modern
            ? colorScheme.inverseSurface
            : AppColor.secondryColor,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: modern ? colorScheme.onInverseSurface : AppColor.whiteColor,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearTrackColor: modern
            ? colorScheme.surfaceContainerHighest
            : AppColor.lightGreyColor,
        circularTrackColor: modern
            ? colorScheme.surfaceContainerHighest
            : AppColor.lightGreyColor,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (modern && states.contains(WidgetState.disabled)) {
            return semanticColors.disabledContainer;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return modern
              ? colorScheme.surfaceContainerHighest
              : AppColor.transparent;
        }),
        side: BorderSide(
          color: modern ? colorScheme.outline : AppColor.borderColor,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppRadius.r4, radiusFactor),
          ),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (modern && states.contains(WidgetState.disabled)) {
            return semanticColors.disabledForeground;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return modern ? colorScheme.onSurfaceVariant : AppColor.greyColor;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (modern && states.contains(WidgetState.disabled)) {
            return semanticColors.disabledForeground;
          }
          if (states.contains(WidgetState.selected)) {
            return modern ? colorScheme.onPrimary : AppColor.whiteColor;
          }
          return modern ? colorScheme.onSurfaceVariant : AppColor.greyColor;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (modern && states.contains(WidgetState.disabled)) {
            return semanticColors.disabledContainer;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return modern
              ? colorScheme.surfaceContainerHighest
              : AppColor.lightGreyColor;
        }),
      ),
    );
  }

  /// الوضع الداكن: نفس الأدوار التي ترسم الوضع الفاتح، لكن على الأسطح
  /// الداكنة المعرّفة في [AppColor]. ألوان العلامة (primary/secondary) تبقى
  /// كما طبّعها استوديو التصميم، فالزر الأساسي يبقى بلون العلامة في الوضعين.
  static ThemeData dark({
    DesignRadiusScale radiusScale = DesignRadiusScale.defaultScale,
    DesignSpacingScale spacingScale = DesignSpacingScale.balanced,
    DesignPreset preset = DesignPreset.classic,
  }) {
    final modern = preset == DesignPreset.modern;
    final radiusFactor = radiusScale.factor;
    final spacingFactor = spacingScale.factor;
    final onSurface = AppColor.darkText;

    final colorScheme = _colorScheme(brightness: Brightness.dark);
    final semanticColors = _semanticColors(dark: true);

    final textTheme = modern
        ? buildMaterial3TextTheme(onSurface)
        : buildTextTheme(onSurface);

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        _scaledRadius(AppDimensions.controlRadius, radiusFactor),
      ),
    );
    final controlPadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.lg * spacingFactor,
      vertical: AppSpacing.md * spacingFactor,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      extensions: [
        semanticColors,
        AppThemeSettings(
          isModern: modern,
          spacingFactor: spacingFactor,
          radiusFactor: radiusFactor,
        ),
      ],
      fontFamily: AppFontFamily.primary,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColor.darkBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColor.darkBackground,
        foregroundColor: onSurface,
        surfaceTintColor: AppColor.transparent,
        elevation: AppElevation.flat,
        scrolledUnderElevation: modern ? AppElevation.raised : 0,
        centerTitle: !modern,
        titleTextStyle: textTheme.titleLarge,
        systemOverlayStyle: SystemUiOverlayStyle(
          // Keep the status bar on the same surface as the app bar. A
          // transparent bar can expose Android's black window background on
          // edge-to-edge devices, which looks like a black strip over the UI.
          statusBarColor: AppColor.darkBackground,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: AppColor.darkSurface,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        iconTheme: IconThemeData(
          size: AppIconSize.xl,
          color: AppColor.darkText,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColor.darkBorder,
        thickness: AppSizes.px1,
        space: AppSizes.px1,
      ),
      iconTheme: const IconThemeData(
        color: AppColor.darkTextSecondary,
        size: AppIconSize.xl,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: colorScheme.onSurfaceVariant,
          minimumSize: Size.square(AppDimensions.tapTargetMin),
          padding: const EdgeInsets.all(AppSpacing.sm),
          shape: RoundedRectangleBorder(
            borderRadius: controlShape.borderRadius,
          ),
        ).copyWith(overlayColor: _stateLayer(colorScheme.onSurfaceVariant)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColor.primaryColor,
          foregroundColor: AppColor.darkText,
          disabledBackgroundColor: modern
              ? semanticColors.disabledContainer
              : AppColor.darkCard,
          disabledForegroundColor: modern
              ? semanticColors.disabledForeground
              : AppColor.darkTextSecondary,
          elevation: AppElevation.flat,
          minimumSize: Size(0, modern ? 54 : AppDimensions.buttonHeight),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: controlShape,
        ).copyWith(overlayColor: _stateLayer(colorScheme.onPrimary)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColor.primaryColor,
          foregroundColor: AppColor.darkText,
          disabledBackgroundColor: modern
              ? semanticColors.disabledContainer
              : AppColor.darkCard,
          disabledForegroundColor: modern
              ? semanticColors.disabledForeground
              : AppColor.darkTextSecondary,
          minimumSize: Size(0, modern ? 54 : AppDimensions.buttonHeight),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: controlShape,
        ).copyWith(overlayColor: _stateLayer(colorScheme.onPrimary)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColor.transparent,
          foregroundColor: AppColor.primaryColor,
          minimumSize: const Size(0, AppDimensions.buttonHeight),
          side: BorderSide(color: AppColor.primaryColor),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: controlShape,
        ).copyWith(overlayColor: _stateLayer(colorScheme.primary)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColor.primaryColor,
          textStyle: textTheme.labelLarge,
        ).copyWith(overlayColor: _stateLayer(colorScheme.primary)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: modern ? colorScheme.surfaceContainerLow : AppColor.darkCard,
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        contentPadding: controlPadding,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: semanticColors.focus),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: const BorderSide(color: AppColor.errorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
          borderSide: const BorderSide(color: AppColor.errorColor),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColor.darkSurface,
        surfaceTintColor: AppColor.transparent,
        elevation: modern ? AppElevation.raised : AppElevation.flat,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.cardRadius, radiusFactor),
          ),
          side: BorderSide(
            color: modern ? colorScheme.outlineVariant : AppColor.darkBorder,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColor.darkSurface,
        surfaceTintColor: AppColor.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.cardRadius, radiusFactor),
          ),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColor.darkSurface,
        surfaceTintColor: AppColor.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(_scaledRadius(AppRadius.r24, radiusFactor)),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColor.darkCard,
        selectedColor: semanticColors.selected,
        side: BorderSide(color: colorScheme.outlineVariant),
        labelStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(
              _scaledRadius(AppDimensions.badgeRadius, radiusFactor),
            ),
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(
          horizontal: AppSpacing.lg * spacingFactor,
        ),
        iconColor: AppColor.darkTextSecondary,
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: modern ? AppSizes.px80 : null,
        elevation: AppElevation.flat,
        backgroundColor: modern ? colorScheme.surface : null,
        indicatorColor: modern ? semanticColors.selected : null,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return (selected ? textTheme.labelMedium : textTheme.bodySmall)
              ?.copyWith(
                color: selected
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
              );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        minWidth: modern ? AppSizes.px80 : null,
        labelType: NavigationRailLabelType.all,
        backgroundColor: modern ? colorScheme.surface : null,
        indicatorColor: modern ? semanticColors.selected : null,
        selectedIconTheme: IconThemeData(color: colorScheme.onSurface),
        unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
        selectedLabelTextStyle: textTheme.labelMedium,
        unselectedLabelTextStyle: textTheme.bodySmall,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: colorScheme.primary,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        labelStyle: textTheme.labelLarge,
        unselectedLabelStyle: textTheme.labelLarge,
        indicatorColor: colorScheme.primary,
        dividerColor: colorScheme.outlineVariant,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: modern
            ? colorScheme.primaryContainer
            : AppColor.primaryColor,
        foregroundColor: modern
            ? colorScheme.onPrimaryContainer
            : AppColor.whiteColor,
        elevation: AppElevation.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppRadius.r16, radiusFactor),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: modern ? colorScheme.surfaceContainer : AppColor.darkSurface,
        surfaceTintColor: AppColor.transparent,
        textStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.cardRadius, radiusFactor),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 500),
        showDuration: MotionTokens.messageHold,
        textStyle: textTheme.labelSmall?.copyWith(color: colorScheme.onSurface),
        decoration: BoxDecoration(
          color: modern
              ? colorScheme.surfaceContainerHighest
              : AppColor.darkSurface,
          borderRadius: BorderRadius.circular(AppRadius.r4),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: modern
            ? colorScheme.inverseSurface
            : AppColor.secondryColor,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: modern ? colorScheme.onInverseSurface : AppColor.darkText,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearTrackColor: modern
            ? colorScheme.surfaceContainerHighest
            : AppColor.darkBorder,
        circularTrackColor: modern
            ? colorScheme.surfaceContainerHighest
            : AppColor.darkBorder,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (modern && states.contains(WidgetState.disabled)) {
            return semanticColors.disabledContainer;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return modern
              ? colorScheme.surfaceContainerHighest
              : AppColor.transparent;
        }),
        side: BorderSide(
          color: modern ? colorScheme.outline : AppColor.darkBorder,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppRadius.r4, radiusFactor),
          ),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (modern && states.contains(WidgetState.disabled)) {
            return semanticColors.disabledForeground;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return modern
              ? colorScheme.onSurfaceVariant
              : AppColor.darkTextSecondary;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (modern && states.contains(WidgetState.disabled)) {
            return semanticColors.disabledForeground;
          }
          if (states.contains(WidgetState.selected)) {
            return modern ? colorScheme.onPrimary : AppColor.darkText;
          }
          return modern
              ? colorScheme.onSurfaceVariant
              : AppColor.darkTextSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (modern && states.contains(WidgetState.disabled)) {
            return semanticColors.disabledContainer;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return modern
              ? colorScheme.surfaceContainerHighest
              : AppColor.darkBorder;
        }),
      ),
    );
  }
}
