import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';

/// Theme-level selection of the shared Admin density profile.
@immutable
class AdminDensityTheme extends ThemeExtension<AdminDensityTheme> {
  const AdminDensityTheme({required this.density});

  const AdminDensityTheme.standard() : density = AppDensity.standard;

  final AppDensity density;

  double get controlHeight => density.controlHeight;
  double get iconButtonExtent => density.iconButtonExtent;
  double get fieldMinHeight => density.fieldMinHeight;
  double get tableRowMinHeight => density.tableRowMinHeight;
  double get listItemMinHeight => density.listItemMinHeight;
  double get navigationItemHeight => density.navigationItemHeight;
  double get filterChipHeight => density.filterChipHeight;
  double get toolbarHeight => density.toolbarHeight;
  double get cellHorizontalPadding => density.cellHorizontalPadding;
  double get touchTargetMin => density.touchTargetMin;

  double controlHeightFor(TargetPlatform platform) => _isTouchPlatform(platform)
      ? _max(density.controlHeight, touchTargetMin)
      : density.controlHeight;

  double iconButtonExtentFor(TargetPlatform platform) =>
      _isTouchPlatform(platform)
      ? _max(density.iconButtonExtent, touchTargetMin)
      : density.iconButtonExtent;

  double fieldHeightFor(TargetPlatform platform) => _isTouchPlatform(platform)
      ? _max(density.fieldMinHeight, touchTargetMin)
      : density.fieldMinHeight;

  double navigationItemHeightFor(TargetPlatform platform) =>
      _isTouchPlatform(platform)
      ? _max(density.navigationItemHeight, touchTargetMin)
      : density.navigationItemHeight;

  static AdminDensityTheme of(BuildContext context) =>
      Theme.of(context).extension<AdminDensityTheme>() ??
      const AdminDensityTheme.standard();

  static bool _isTouchPlatform(TargetPlatform platform) => switch (platform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => true,
    _ => false,
  };

  static double _max(double a, double b) => a > b ? a : b;

  @override
  AdminDensityTheme copyWith({AppDensity? density}) =>
      AdminDensityTheme(density: density ?? this.density);

  @override
  AdminDensityTheme lerp(
    covariant ThemeExtension<AdminDensityTheme>? other,
    double t,
  ) {
    if (other is! AdminDensityTheme) return this;
    return t < 0.5 ? this : other;
  }
}
