import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';

void main() {
  test('customer reader keeps radius and spacing scales from Theme Studio', () {
    final theme = PublishedTheme.fromJson({
      'radius_scale': 'round',
      'spacing_scale': 'spacious',
    });

    expect(theme.radiusScale, DesignRadiusScale.round);
    expect(theme.spacingScale, DesignSpacingScale.spacious);
    expect(theme.toJson(), {
      'radius_scale': 'round',
      'spacing_scale': 'spacious',
    });
    expect(
      PublishedTheme.fromJson(theme.toJson()),
      theme,
      reason: 'Theme document read/write must preserve both selected scales.',
    );
  });

  test('Modern preset supplies editorial built-in component defaults', () {
    final modern = PublishedTheme.fromJson({'preset': 'modern'});
    expect(
      const PublishedTheme(preset: DesignPreset.modern).componentVariants,
      DesignComponentVariants.modern,
    );
    expect(modern.componentVariants.productCard, ProductCardVariant.editorial);
    expect(modern.componentVariants.homeHeader, HomeHeaderVariant.editorial);
    expect(
      modern.componentVariants.bottomNavigation,
      BottomNavigationVariant.floating,
    );
    expect(
      modern.toJson()['component_variants'],
      {
        'product_card': 'editorial',
        'home_header': 'editorial',
        'bottom_navigation': 'floating',
      },
      reason:
          'Default variants become explicit so an editor can override them.',
    );

    final explicitClassic = PublishedTheme.fromJson({
      'preset': 'modern',
      'component_variants': {
        'product_card': 'classic',
        'home_header': 'classic',
        'bottom_navigation': 'classic',
      },
    });
    expect(explicitClassic.componentVariants, DesignComponentVariants.none);
    expect(explicitClassic.toJson()['component_variants'], {
      'product_card': 'classic',
      'home_header': 'classic',
      'bottom_navigation': 'classic',
    });
  });

  test('Classic Material geometry and spacing stay at baseline values', () {
    final theme = ThemeClass.light();
    final cardShape = theme.cardTheme.shape! as RoundedRectangleBorder;

    expect(
      cardShape.borderRadius,
      BorderRadius.circular(AppDimensions.cardRadius),
    );
    expect(
      theme.inputDecorationTheme.contentPadding,
      const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
    );
  });

  test('Modern composes a different editorial component theme', () {
    final classic = ThemeClass.light();
    final modern = ThemeClass.light(preset: DesignPreset.modern);

    expect(classic.appBarTheme.centerTitle, isTrue);
    expect(modern.appBarTheme.centerTitle, isFalse);
    expect(classic.cardTheme.elevation, AppElevation.flat);
    expect(modern.cardTheme.elevation, AppElevation.raised);
    expect(modern.textTheme.titleLarge!.fontSize, 22);
    expect(modern.textTheme.titleLarge!.fontWeight, FontWeight.w400);
    expect(
      ThemeClass.dark(preset: DesignPreset.modern).appBarTheme.centerTitle,
      isFalse,
    );
  });

  test('published scales affect shared Material components', () {
    final theme = ThemeClass.light(
      radiusScale: DesignRadiusScale.round,
      spacingScale: DesignSpacingScale.spacious,
    );
    final cardShape = theme.cardTheme.shape! as RoundedRectangleBorder;

    expect(
      cardShape.borderRadius,
      BorderRadius.circular(AppDimensions.cardRadius * 1.75),
    );
    expect(
      theme.inputDecorationTheme.contentPadding,
      EdgeInsets.symmetric(
        horizontal: AppSpacing.lg * 1.12,
        vertical: AppSpacing.md * 1.12,
      ),
    );
    expect(
      theme.filledButtonTheme.style!.padding!.resolve({}),
      EdgeInsets.symmetric(
        horizontal: AppSpacing.lg * 1.12,
        vertical: AppSpacing.md * 1.12,
      ),
    );
  });

  test('unknown radius scale is rejected by the customer contract', () {
    expect(PublishedTheme.isValid({'radius_scale': 'giant'}), isFalse);
  });
}
