import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/admin_density_theme.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

/// Shared refresh action whose visual extent follows the active density while
/// preserving the minimum target size on touch platforms.
class AdminRefreshAction extends StatelessWidget {
  const AdminRefreshAction({
    super.key,
    required this.busy,
    required this.onRefresh,
    this.tooltip,
  });

  final bool busy;
  final VoidCallback onRefresh;

  /// تلميح الزر لقارئ الشاشة؛ يقصور على «تحديث».
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extent = AdminDensityTheme.of(context)
        .iconButtonExtentFor(defaultTargetPlatform);
    return IconButton(
      tooltip: tooltip ?? S.refresh,
      onPressed: busy ? null : onRefresh,
      style: IconButton.styleFrom(
        fixedSize: Size.square(extent),
        backgroundColor: adminTintedSurfaceColor(theme),
      ),
      icon: busy
          ? const SizedBox(
              width: AppSizes.px16,
              height: AppSizes.px16,
              child: CircularProgressIndicator(strokeWidth: AppSizes.px2),
            )
          : AppIcon(
              AppIcons.refresh,
              size: AppSizes.px18,
              color: adminBodyColor(theme),
            ),
    );
  }
}
