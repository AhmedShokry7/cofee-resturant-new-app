import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/admin_density_theme.dart';
import 'package:admin_app/core/theme/admin_semantic_colors.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_theme.dart';
import 'package:admin_app/core/theme/typography.dart';

/// Builds the shared Material 3 themes used by the Admin application.
class ThemeClass {
  ThemeClass._();

  static ThemeData light({AppDensity density = AppDensity.standard}) =>
      _build(dark: false, densityProfile: density);

  static ThemeData dark({AppDensity density = AppDensity.standard}) =>
      _build(dark: true, densityProfile: density);

  static ThemeData _build({
    required bool dark,
    required AppDensity densityProfile,
  }) {
    final scheme = dark ? _darkScheme : _lightScheme;
    final surface = scheme.surface;
    final border = scheme.outlineVariant;
    final radius = BorderRadius.circular(AppRadius.lg);
    final textTheme = AppTypography.material3.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    final density = AdminDensityTheme(density: densityProfile);
    final controlHeight = density.controlHeightFor(defaultTargetPlatform);
    final iconButtonExtent = density.iconButtonExtentFor(defaultTargetPlatform);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppTheme.instance.font.family,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      scaffoldBackgroundColor: dark
          ? AppColor.darkBackground
          : AppColor.surfaceColor,
      extensions: <ThemeExtension<dynamic>>[
        dark ? AdminSemanticColors.dark : AdminSemanticColors.light,
        density,
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: AppColor.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      dividerTheme: DividerThemeData(
        color: border,
        thickness: AppDimensions.borderHairline,
        space: AppDimensions.dividerSpace,
      ),
      iconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.surfaceContainerHighest,
          disabledForegroundColor: scheme.onSurface.withValues(alpha: .38),
          elevation: 0,
          minimumSize: Size(0, controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(0, controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: border),
          minimumSize: Size(0, controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: Size(0, controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: scheme.onSurfaceVariant,
          minimumSize: Size.square(iconButtonExtent),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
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
            color: scheme.primary,
            width: AppDimensions.borderFocus,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(
            color: scheme.error,
            width: AppDimensions.borderFocus,
          ),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        surfaceTintColor: AppColor.transparent,
        elevation: AppElevation.none,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: AppColor.transparent,
        elevation: AppElevation.dialog,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: AppColor.transparent,
        elevation: AppElevation.dialog,
        shape: RoundedRectangleBorder(borderRadius: radius),
        headerBackgroundColor: scheme.primary,
        headerForegroundColor: scheme.onPrimary,
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: .38);
          }
          if (states.contains(WidgetState.selected)) return scheme.onPrimary;
          return scheme.onSurface;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return null;
        }),
        todayForegroundColor: WidgetStatePropertyAll(scheme.primary),
        todayBorder: BorderSide(color: scheme.primary),
        rangePickerBackgroundColor: scheme.surfaceContainerHigh,
        rangePickerSurfaceTintColor: AppColor.transparent,
        rangePickerShape: RoundedRectangleBorder(borderRadius: radius),
        rangePickerHeaderBackgroundColor: scheme.primary,
        rangePickerHeaderForegroundColor: scheme.onPrimary,
        rangeSelectionBackgroundColor: scheme.primaryContainer,
        dividerColor: scheme.outlineVariant,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: scheme.surfaceContainerHighest,
          border: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(
              color: scheme.primary,
              width: AppDimensions.borderFocus,
            ),
          ),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        elevation: AppElevation.dialog,
        shape: RoundedRectangleBorder(borderRadius: radius),
        dialBackgroundColor: scheme.surfaceContainerHighest,
        dialHandColor: scheme.primary,
        dialTextColor: scheme.onSurface,
        dayPeriodColor: scheme.primaryContainer,
        dayPeriodTextColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
        ),
        hourMinuteColor: scheme.surfaceContainerHighest,
        hourMinuteTextColor: scheme.onSurface,
        dayPeriodBorderSide: BorderSide(color: scheme.outlineVariant),
        entryModeIconColor: scheme.onSurfaceVariant,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        modalBackgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: AppColor.transparent,
        elevation: AppElevation.overlay,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: TextStyle(color: scheme.onInverseSurface),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
        behavior: SnackBarBehavior.floating,
        elevation: AppElevation.overlay,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return AppColor.transparent;
        }),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xs),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.onSurfaceVariant;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.onPrimary;
          return scheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.primary;
          }
          return scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStatePropertyAll(scheme.outlineVariant),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHighest,
        selectedColor: scheme.secondaryContainer,
        disabledColor: scheme.surfaceContainerLow,
        secondarySelectedColor: scheme.secondaryContainer,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        labelStyle: AppTypography.material3.labelLarge,
        secondaryLabelStyle: AppTypography.material3.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        dividerColor: scheme.outlineVariant,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(scheme.surfaceContainerHighest),
        dataRowMinHeight: density.tableRowMinHeight,
        dataRowMaxHeight: AppDimensions.tableRowMaxHeight,
        headingTextStyle: AppTypography.tableHeader(AppTypography.material3)
            .copyWith(color: scheme.onSurfaceVariant),
        dataTextStyle: AppTypography.tableCell(AppTypography.material3)
            .copyWith(color: scheme.onSurface),
        dividerThickness: AppDimensions.borderHairline,
        horizontalMargin: density.cellHorizontalPadding,
        columnSpacing: AppDimensions.tableColumnGap,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        shape: RoundedRectangleBorder(borderRadius: radius),
        minVerticalPadding: AppSpacing.sm,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.secondaryContainer,
        selectedIconTheme: IconThemeData(color: scheme.onSecondaryContainer),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: AppTypography.navigationLabel(
          AppTypography.material3,
        ).copyWith(color: scheme.onSurface),
        unselectedLabelTextStyle: AppTypography.navigationLabel(
          AppTypography.material3,
        ).copyWith(color: scheme.onSurfaceVariant),
      ),
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
    );
  }

  static const ColorScheme _lightScheme = ColorScheme.light(
    primary: AppColor.primaryColor,
    onPrimary: AppColor.whiteColor,
    primaryContainer: AppColor.secondaryColor,
    onPrimaryContainer: AppColor.schemeLightOnPrimaryContainer,
    inversePrimary: AppColor.schemeLightInversePrimary,
    secondary: AppColor.schemeLightSecondary,
    onSecondary: AppColor.whiteColor,
    secondaryContainer: AppColor.schemeLightSecondaryContainer,
    onSecondaryContainer: AppColor.schemeLightOnSecondaryContainer,
    tertiary: AppColor.adminInfo,
    onTertiary: AppColor.whiteColor,
    tertiaryContainer: AppColor.adminInfoSurface,
    onTertiaryContainer: AppColor.schemeLightOnTertiaryContainer,
    error: AppColor.errorColor,
    onError: AppColor.whiteColor,
    errorContainer: AppColor.schemeLightErrorContainer,
    onErrorContainer: AppColor.schemeLightOnErrorContainer,
    surface: AppColor.whiteColor,
    onSurface: AppColor.adminHeading,
    onSurfaceVariant: AppColor.adminBody,
    surfaceDim: AppColor.schemeLightSurfaceDim,
    surfaceBright: AppColor.whiteColor,
    surfaceContainerLowest: AppColor.whiteColor,
    surfaceContainerLow: AppColor.schemeLightSurfaceContainerLow,
    surfaceContainer: AppColor.schemeLightSurfaceContainer,
    surfaceContainerHigh: AppColor.schemeLightSurfaceContainerHigh,
    surfaceContainerHighest: AppColor.lightGreyColor,
    outline: AppColor.schemeLightOutline,
    outlineVariant: AppColor.adminCardBorder,
    shadow: AppColor.blackColor,
    scrim: AppColor.blackColor,
    inverseSurface: AppColor.schemeLightInverseSurface,
    onInverseSurface: AppColor.schemeLightOnInverseSurface,
    surfaceTint: AppColor.primaryColor,
  );

  static const ColorScheme _darkScheme = ColorScheme.dark(
    primary: AppColor.schemeDarkPrimary,
    onPrimary: AppColor.schemeDarkOnPrimary,
    primaryContainer: AppColor.schemeDarkPrimaryContainer,
    onPrimaryContainer: AppColor.schemeDarkOnPrimaryContainer,
    inversePrimary: AppColor.primaryColor,
    secondary: AppColor.schemeDarkSecondary,
    onSecondary: AppColor.schemeDarkOnSecondary,
    secondaryContainer: AppColor.schemeDarkSecondaryContainer,
    onSecondaryContainer: AppColor.schemeDarkOnSecondaryContainer,
    tertiary: AppColor.schemeDarkTertiary,
    onTertiary: AppColor.schemeLightOnTertiaryContainer,
    tertiaryContainer: AppColor.schemeDarkTertiaryContainer,
    onTertiaryContainer: AppColor.schemeDarkOnTertiaryContainer,
    error: AppColor.schemeDarkError,
    onError: AppColor.schemeDarkOnError,
    errorContainer: AppColor.schemeDarkErrorContainer,
    onErrorContainer: AppColor.schemeDarkOnErrorContainer,
    surface: AppColor.schemeDarkSurface,
    onSurface: AppColor.darkText,
    onSurfaceVariant: AppColor.darkTextSecondary,
    surfaceDim: AppColor.schemeDarkSurfaceDim,
    surfaceBright: AppColor.schemeDarkSurfaceBright,
    surfaceContainerLowest: AppColor.schemeDarkSurfaceContainerLowest,
    surfaceContainerLow: AppColor.schemeDarkSurfaceContainerLow,
    surfaceContainer: AppColor.darkSurface,
    surfaceContainerHigh: AppColor.schemeDarkSurfaceContainerHigh,
    surfaceContainerHighest: AppColor.darkSurfaceContainer,
    outline: AppColor.schemeDarkOutline,
    outlineVariant: AppColor.darkBorder,
    shadow: AppColor.blackColor,
    scrim: AppColor.blackColor,
    inverseSurface: AppColor.schemeDarkInverseSurface,
    onInverseSurface: AppColor.schemeDarkOnInverseSurface,
    surfaceTint: AppColor.schemeDarkPrimary,
  );
}
