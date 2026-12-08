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
    onPrimaryContainer: Color(0xFF073D31),
    inversePrimary: Color(0xFF4F9B7D),
    secondary: Color(0xFF42665A),
    onSecondary: AppColor.whiteColor,
    secondaryContainer: Color(0xFFDCEBE3),
    onSecondaryContainer: Color(0xFF173B2F),
    tertiary: AppColor.adminInfo,
    onTertiary: AppColor.whiteColor,
    tertiaryContainer: AppColor.adminInfoSurface,
    onTertiaryContainer: Color(0xFF293656),
    error: AppColor.errorColor,
    onError: AppColor.whiteColor,
    errorContainer: Color(0xFFFDE9E7),
    onErrorContainer: Color(0xFF771C19),
    surface: AppColor.whiteColor,
    onSurface: AppColor.adminHeading,
    onSurfaceVariant: AppColor.adminBody,
    surfaceDim: Color(0xFFE9EFEB),
    surfaceBright: AppColor.whiteColor,
    surfaceContainerLowest: AppColor.whiteColor,
    surfaceContainerLow: Color(0xFFFAFCFA),
    surfaceContainer: Color(0xFFF5F8F5),
    surfaceContainerHigh: Color(0xFFEFF3EF),
    surfaceContainerHighest: AppColor.lightGreyColor,
    outline: Color(0xFF6E7D74),
    outlineVariant: AppColor.adminCardBorder,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF2E3934),
    onInverseSurface: Color(0xFFF1F5F2),
    surfaceTint: AppColor.primaryColor,
  );

  static const ColorScheme _darkScheme = ColorScheme.dark(
    primary: Color(0xFF88D5B7),
    onPrimary: Color(0xFF00382D),
    primaryContainer: Color(0xFF00513F),
    onPrimaryContainer: Color(0xFFA3EFD1),
    inversePrimary: AppColor.primaryColor,
    secondary: Color(0xFFA8CBBB),
    onSecondary: Color(0xFF193B30),
    secondaryContainer: Color(0xFF26473B),
    onSecondaryContainer: Color(0xFFC4E9D7),
    tertiary: Color(0xFFBFC8F1),
    onTertiary: Color(0xFF293656),
    tertiaryContainer: Color(0xFF3C4B75),
    onTertiaryContainer: Color(0xFFE0E5FF),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF680E11),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF151D28),
    onSurface: AppColor.darkText,
    onSurfaceVariant: AppColor.darkTextSecondary,
    surfaceDim: Color(0xFF0E151E),
    surfaceBright: Color(0xFF343E4B),
    surfaceContainerLowest: Color(0xFF0A1119),
    surfaceContainerLow: Color(0xFF111A25),
    surfaceContainer: AppColor.darkSurface,
    surfaceContainerHigh: Color(0xFF202B39),
    surfaceContainerHighest: AppColor.darkSurfaceContainer,
    outline: Color(0xFF8998A7),
    outlineVariant: AppColor.darkBorder,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFE0E7E2),
    onInverseSurface: Color(0xFF29332E),
    surfaceTint: Color(0xFF88D5B7),
  );
}
