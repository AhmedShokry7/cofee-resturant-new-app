import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/theme/app_color.dart';

/// Restrained elevation treatments for surfaces that need separation from the
/// page canvas. Most Admin grouping should remain flat and use whitespace.
abstract final class AppShadows {
  AppShadows._();

  static const BoxShadow soft = BoxShadow(
    color: AppColor.inkWashFaint,
    blurRadius: 24,
    offset: Offset(0, 5),
  );
}
