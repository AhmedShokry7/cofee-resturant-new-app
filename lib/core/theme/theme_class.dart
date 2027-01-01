import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app_color.dart';
import 'tokens.dart';
import 'typography.dart';

import 'package:new_coffee/features/design/data/model/published_design.dart';

/// The theme: the single place a colour role, a radius, a control height or a
/// text style is decided, so a page never restates any of them.
///
/// One family serves both languages ([AppFontFamily.primary]) and one radius
/// scale serves every shape ([AppRadius] through [AppDimensions]). Anything a
/// component needs that is not here is added here first, never locally.
class ThemeClass {
  ThemeClass._();

  static double _scaledRadius(double base, double factor) => base * factor;

  /// Local payment palette: ivory/champagne surfaces and the live brand green.
  /// It is scoped to the payment routes, so the application theme is unchanged.
  static ThemeData payment({required ThemeData base}) {
    final colors = base.colorScheme.copyWith(
      brightness: Brightness.light,
      primary: AppColor.primaryColor,
      onPrimary: AppColor.whiteColor,
      surface: AppColor.paymentField,
      onSurface: AppColor.paymentInk,
      surfaceContainerHighest: AppColor.paymentIvory,
      onSurfaceVariant: AppColor.paymentMutedInk,
      outline: AppColor.modernBorder,
      outlineVariant: AppColor.modernBorder,
    );
    final text = base.textTheme.apply(
      bodyColor: AppColor.paymentInk,
      displayColor: AppColor.paymentInk,
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppDimensions.buttonRadius),
      borderSide: const BorderSide(color: AppColor.modernBorder),
    );

    return base.copyWith(
      brightness: Brightness.light,
      colorScheme: colors,
      textTheme: text,
      scaffoldBackgroundColor: AppColor.paymentIvory,
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: AppColor.paymentIvory,
        foregroundColor: AppColor.paymentInk,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: AppColor.paymentInk,
        ),
        iconTheme: const IconThemeData(color: AppColor.paymentInk),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: AppColor.paymentIvory,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: AppColor.paymentIvory,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      ),
      iconTheme: const IconThemeData(color: AppColor.paymentMutedInk),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: AppColor.paymentField,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(
            color: AppColor.primaryColor,
            width: AppDimensions.paymentFocusBorderWidth,
          ),
        ),
        hintStyle: text.bodyMedium?.copyWith(color: AppColor.paymentMutedInk),
        labelStyle: text.bodyMedium?.copyWith(color: AppColor.paymentMutedInk),
      ),
      cardTheme: base.cardTheme.copyWith(
        color: AppColor.paymentField,
        surfaceTintColor: AppColor.transparent,
      ),
      dividerTheme: base.dividerTheme.copyWith(color: AppColor.modernBorder),
    );
  }

  static ThemeData light({
    DesignRadiusScale radiusScale = DesignRadiusScale.defaultScale,
    DesignSpacingScale spacingScale = DesignSpacingScale.balanced,
    DesignPreset preset = DesignPreset.classic,
  }) {
    final modern = preset == DesignPreset.modern;
    final radiusFactor = radiusScale.factor;
    final spacingFactor = spacingScale.factor;
    final onSurface = AppColor.textPrimary;

    final colorScheme = ColorScheme.light(
      primary: AppColor.primaryColor,
      onPrimary: AppColor.whiteColor,
      primaryContainer: AppColor.primarySoft,
      onPrimaryContainer: AppColor.primaryColorDeep,
      secondary: AppColor.secondryColor,
      onSecondary: AppColor.whiteColor,
      tertiary: AppColor.successColorDeep,
      onTertiary: AppColor.whiteColor,
      error: AppColor.errorColor,
      onError: AppColor.whiteColor,
      surface: AppColor.cardSurface,
      onSurface: onSurface,
      surfaceContainerHighest: AppColor.lightGreyColor,
      onSurfaceVariant: AppColor.textSecondary,
      outline: AppColor.borderColor,
      outlineVariant: AppColor.borderColor,
      scrim: AppColor.scrimColor,
    );

    final baseTextTheme = buildTextTheme(onSurface);
    final textTheme = modern
        ? baseTextTheme.copyWith(
            titleLarge: baseTextTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.35,
            ),
            titleMedium: baseTextTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
            headlineSmall: baseTextTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          )
        : baseTextTheme;

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
      ),
    );
    final controlPadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.lg * spacingFactor,
      vertical: AppSpacing.md * spacingFactor,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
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
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: AppColor.background,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: AppColor.background,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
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
          foregroundColor: AppColor.greyColor,
          minimumSize: Size.square(AppDimensions.tapTargetMin),
          padding: const EdgeInsets.all(AppSpacing.sm),
          shape: RoundedRectangleBorder(
            borderRadius: buttonShape.borderRadius,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColor.primaryColor,
          foregroundColor: AppColor.whiteColor,
          disabledBackgroundColor: AppColor.lightGreyColor,
          disabledForegroundColor: AppColor.greyColor,
          elevation: AppElevation.flat,
          minimumSize: Size(0, modern ? 54 : AppDimensions.buttonHeight),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: buttonShape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColor.primaryColor,
          foregroundColor: AppColor.whiteColor,
          disabledBackgroundColor: AppColor.lightGreyColor,
          disabledForegroundColor: AppColor.greyColor,
          minimumSize: Size(0, modern ? 54 : AppDimensions.buttonHeight),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColor.transparent,
          foregroundColor: AppColor.primaryColor,
          minimumSize: const Size(0, AppDimensions.buttonHeight),
          side: BorderSide(color: AppColor.primaryColor),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: buttonShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColor.primaryColor,
          textStyle: textTheme.labelLarge,
          shape: buttonShape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: modern ? AppColor.cardSurface : AppColor.lightGreyColor,
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: AppColor.inputTextColor,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: AppColor.inputTextColor,
        ),
        contentPadding: controlPadding,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: AppColor.borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: AppColor.borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: AppColor.greyColor),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: const BorderSide(color: AppColor.errorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: const BorderSide(color: AppColor.errorColor),
        ),
      ),
      // المؤشر والتحديد ومقابضه بلون الرصاصي الموحّد نفسه في كل الحقول.
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColor.greyColor,
        selectionColor: AppColor.greyColor.withAlpha(64),
        selectionHandleColor: AppColor.greyColor,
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
          side: BorderSide(color: AppColor.borderColor),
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
        selectedColor: AppColor.primaryColor,
        side: BorderSide(color: AppColor.borderColor),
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
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColor.secondryColor,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColor.whiteColor,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColor.primaryColor,
        linearTrackColor: AppColor.lightGreyColor,
        circularTrackColor: AppColor.lightGreyColor,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColor.primaryColor;
          }
          return AppColor.transparent;
        }),
        side: BorderSide(color: AppColor.borderColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppRadius.r4, radiusFactor),
          ),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColor.primaryColor;
          }
          return AppColor.greyColor;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColor.whiteColor;
          }
          return AppColor.greyColor;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColor.primaryColor;
          }
          return AppColor.lightGreyColor;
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

    final colorScheme = ColorScheme.dark(
      primary: AppColor.primaryColor,
      onPrimary: AppColor.darkText,
      primaryContainer: AppColor.darkCard,
      onPrimaryContainer: AppColor.darkText,
      secondary: AppColor.secondryColor,
      onSecondary: AppColor.darkText,
      tertiary: AppColor.successColor,
      onTertiary: AppColor.darkText,
      error: AppColor.errorColor,
      onError: AppColor.darkText,
      surface: AppColor.darkSurface,
      onSurface: onSurface,
      surfaceContainerHighest: AppColor.darkCard,
      onSurfaceVariant: AppColor.darkTextSecondary,
      outline: AppColor.darkBorder,
      outlineVariant: AppColor.darkBorder,
      scrim: AppColor.scrimColor,
    );

    final baseTextTheme = buildTextTheme(onSurface);
    final textTheme = modern
        ? baseTextTheme.copyWith(
            titleLarge: baseTextTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.35,
            ),
            titleMedium: baseTextTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
            headlineSmall: baseTextTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          )
        : baseTextTheme;

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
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
          foregroundColor: AppColor.darkTextSecondary,
          minimumSize: Size.square(AppDimensions.tapTargetMin),
          padding: const EdgeInsets.all(AppSpacing.sm),
          shape: RoundedRectangleBorder(
            borderRadius: buttonShape.borderRadius,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColor.primaryColor,
          foregroundColor: AppColor.darkText,
          disabledBackgroundColor: AppColor.darkCard,
          disabledForegroundColor: AppColor.darkTextSecondary,
          elevation: AppElevation.flat,
          minimumSize: Size(0, modern ? 54 : AppDimensions.buttonHeight),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: buttonShape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColor.primaryColor,
          foregroundColor: AppColor.darkText,
          disabledBackgroundColor: AppColor.darkCard,
          disabledForegroundColor: AppColor.darkTextSecondary,
          minimumSize: Size(0, modern ? 54 : AppDimensions.buttonHeight),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColor.transparent,
          foregroundColor: AppColor.primaryColor,
          minimumSize: const Size(0, AppDimensions.buttonHeight),
          side: BorderSide(color: AppColor.primaryColor),
          padding: controlPadding,
          textStyle: textTheme.labelLarge,
          shape: buttonShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColor.primaryColor,
          textStyle: textTheme.labelLarge,
          shape: buttonShape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: modern ? AppColor.darkSurface : AppColor.darkCard,
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: AppColor.inputTextColor,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: AppColor.inputTextColor,
        ),
        contentPadding: controlPadding,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: AppColor.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: AppColor.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: BorderSide(color: AppColor.greyColor),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: const BorderSide(color: AppColor.errorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.buttonRadius, radiusFactor),
          ),
          borderSide: const BorderSide(color: AppColor.errorColor),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColor.greyColor,
        selectionColor: AppColor.greyColor.withAlpha(64),
        selectionHandleColor: AppColor.greyColor,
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
          side: BorderSide(color: AppColor.darkBorder),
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
        selectedColor: AppColor.primaryColor,
        side: BorderSide(color: AppColor.darkBorder),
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
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColor.secondryColor,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColor.darkText,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppDimensions.controlRadius, radiusFactor),
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColor.primaryColor,
        linearTrackColor: AppColor.darkBorder,
        circularTrackColor: AppColor.darkBorder,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColor.primaryColor;
          }
          return AppColor.transparent;
        }),
        side: BorderSide(color: AppColor.darkBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _scaledRadius(AppRadius.r4, radiusFactor),
          ),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColor.primaryColor;
          }
          return AppColor.darkTextSecondary;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColor.darkText;
          }
          return AppColor.darkTextSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColor.primaryColor;
          }
          return AppColor.darkBorder;
        }),
      ),
    );
  }
}
