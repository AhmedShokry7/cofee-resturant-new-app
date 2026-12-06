import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

/// زر إعادة القراءة الموحّد في ترويسات صفحات الأدمن: أيقونة ١٨ على سطح
/// مصقول ٣٦. أثناء القراءة تحلّ دوّارة الاستبدال محل الأيقونة ويُعطَّل
/// الضغط. هذا هو التنفيذ الوحيد — صفحات الميزات تستعيره ولا ترسم مثيلًا.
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
    return IconButton(
      tooltip: tooltip ?? S.refresh,
      onPressed: busy ? null : onRefresh,
      style: IconButton.styleFrom(
        fixedSize: const Size(AppSizes.px36, AppSizes.px36),
        backgroundColor: adminTintedSurfaceColor(theme),
      ),
      icon: busy
          ? const SizedBox(
              width: AppSizes.px16,
              height: AppSizes.px16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : AppIcon(
              AppIcons.refresh,
              size: AppSizes.px18,
              color: adminBodyColor(theme),
            ),
    );
  }
}
