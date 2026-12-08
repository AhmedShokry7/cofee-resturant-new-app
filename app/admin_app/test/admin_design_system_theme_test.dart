import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/admin_density_theme.dart';
import 'package:admin_app/core/theme/admin_semantic_colors.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_theme.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Material 3 Admin theme', () {
    test('defines the full light and dark ColorScheme roles', () {
      final light = ThemeClass.light();
      final dark = ThemeClass.dark();

      expect(light.useMaterial3, isTrue);
      expect(dark.useMaterial3, isTrue);
      expect(light.colorScheme.primary, AppColor.primaryColor);
      expect(light.colorScheme.primaryContainer, isNotNull);
      expect(light.colorScheme.tertiary, isNotNull);
      expect(light.colorScheme.tertiaryContainer, isNotNull);
      expect(light.colorScheme.surfaceDim, isNotNull);
      expect(light.colorScheme.surfaceBright, isNotNull);
      expect(light.colorScheme.surfaceContainerLowest, isNotNull);
      expect(light.colorScheme.surfaceContainerLow, isNotNull);
      expect(light.colorScheme.surfaceContainer, isNotNull);
      expect(light.colorScheme.surfaceContainerHigh, isNotNull);
      expect(light.colorScheme.surfaceContainerHighest, isNotNull);
      expect(light.colorScheme.outlineVariant, isNotNull);
      expect(light.colorScheme.inverseSurface, isNotNull);
      expect(light.colorScheme.inversePrimary, isNotNull);
      expect(light.colorScheme.scrim, isNotNull);
      expect(light.colorScheme.shadow, isNotNull);
      expect(light.textTheme.displayLarge?.color, light.colorScheme.onSurface);
      expect(light.textTheme.bodyMedium?.color, light.colorScheme.onSurface);
      expect(dark.colorScheme.primary, isNot(light.colorScheme.primary));
      expect(dark.colorScheme.surface, isNot(light.colorScheme.surface));
      expect(dark.colorScheme.errorContainer, isNotNull);
      expect(dark.textTheme.displayLarge?.color, dark.colorScheme.onSurface);
      expect(dark.textTheme.bodyMedium?.color, dark.colorScheme.onSurface);
      expect(
        light.datePickerTheme.rangeSelectionBackgroundColor,
        light.colorScheme.primaryContainer,
      );
      expect(
        dark.datePickerTheme.rangePickerHeaderBackgroundColor,
        dark.colorScheme.primary,
      );
      expect(
        light.timePickerTheme.dialBackgroundColor,
        light.colorScheme.surfaceContainerHighest,
      );
    });

    test('maps the Material 3 type ramp to semantic Admin roles', () {
      final type = ThemeClass.light().textTheme;

      expect(type.displayLarge?.fontSize, 57);
      expect(type.displayMedium?.fontSize, 45);
      expect(type.displaySmall?.fontSize, 36);
      expect(type.headlineLarge?.fontSize, 32);
      expect(type.headlineMedium?.fontSize, 28);
      expect(type.headlineSmall?.fontSize, 24);
      expect(type.titleLarge?.fontSize, 22);
      expect(type.titleMedium?.fontSize, 16);
      expect(type.titleSmall?.fontSize, 14);
      expect(type.bodyLarge?.fontSize, 16);
      expect(type.bodyMedium?.fontSize, 14);
      expect(type.bodySmall?.fontSize, 12);
      expect(type.labelLarge?.fontSize, 14);
      expect(type.labelMedium?.fontSize, 12);
      expect(type.labelSmall?.fontSize, 11);
      expect(
        AdminFontFamily.values.map((font) => font.family),
        contains('IBM Plex Sans Arabic'),
      );
      expect(
        AppTypography.financialAmount(type).fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });

    test('provides all business status pairs with readable contrast', () {
      for (final palette in [
        AdminSemanticColors.light,
        AdminSemanticColors.dark,
      ]) {
        for (final status in <AdminStatusColors>[
          palette.success,
          palette.warning,
          palette.information,
          palette.pending,
          palette.failed,
          palette.cancelled,
          palette.refunded,
          palette.paid,
          palette.unpaid,
          palette.active,
          palette.inactive,
          palette.draft,
          palette.published,
          palette.financialPositive,
          palette.financialNegative,
        ]) {
          expect(
            _contrastRatio(status.foreground, status.container),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    });

    test('selects shared density profiles without shrinking touch targets', () {
      expect(
        AppDensity.compact.controlHeight,
        lessThan(AppDensity.standard.controlHeight),
      );
      expect(
        AppDensity.standard.controlHeight,
        lessThan(AppDensity.comfortable.controlHeight),
      );
      for (final density in AppDensity.values) {
        expect(density.touchTargetMin, 48);
      }
      expect(const AdminDensityTheme.standard().density, AppDensity.standard);
      expect(AppDensity.standard.tableRowMinHeight, 48);
      expect(AppDensity.compact.filterChipHeight, 28);
      expect(
        const AdminDensityTheme(density: AppDensity.compact)
            .controlHeightFor(TargetPlatform.android),
        48,
      );
      expect(
        const AdminDensityTheme(density: AppDensity.compact)
            .controlHeightFor(TargetPlatform.windows),
        32,
      );
      expect(
        ThemeClass.light(density: AppDensity.compact)
            .extension<AdminDensityTheme>()
            ?.density,
        AppDensity.compact,
      );
    });
  });
}

double _contrastRatio(Color foreground, Color background) {
  final lighter = foreground.computeLuminance() > background.computeLuminance()
      ? foreground.computeLuminance()
      : background.computeLuminance();
  final darker = foreground.computeLuminance() < background.computeLuminance()
      ? foreground.computeLuminance()
      : background.computeLuminance();
  return (lighter + 0.05) / (darker + 0.05);
}
