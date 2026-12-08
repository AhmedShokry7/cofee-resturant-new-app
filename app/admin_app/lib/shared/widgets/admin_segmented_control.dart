import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/admin_density_theme.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

/// مفتاح تبديل مصغّر يختار خيارًا واحدًا من قائمة نصية قصيرة،
/// ويُظهر الخيار النشط على بطاقة فاتحة داخل مسار ملوّن.
class AdminSegmentedControl extends StatelessWidget {
  const AdminSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  /// الخيارات النصية بترتيب العرض.
  final List<String> options;

  /// الخيار النشط حاليًا، ويجب أن يكون أحد [options].
  final String selected;

  /// تُستدعى فقط عند اختيار خيار مختلف عن [selected].
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(AppRadius.pill);
    final density = AdminDensityTheme.of(context);
    final profileHeight = density.filterChipHeight;
    final touchPlatform = switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => false,
    };
    final controlHeight = touchPlatform
        ? (profileHeight < density.touchTargetMin
              ? density.touchTargetMin
              : profileHeight)
        : profileHeight;
    return Material(
      color: adminTintedSurfaceColor(theme),
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: controlHeight,
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.px2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final option in options) _segment(theme, option, radius),
            ],
          ),
        ),
      ),
    );
  }

  /// يبني قطعة واحدة قابلة للنقر والتركيز مع حالة اختيارها.
  Widget _segment(ThemeData theme, String option, BorderRadius radius) {
    final isSelected = option == selected;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Ink(
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.surface
              : theme.colorScheme.surfaceContainerLow,
          borderRadius: radius,
        ),
        child: InkWell(
          onTap: () {
            if (!isSelected) onChanged(option);
          },
          borderRadius: radius,
          focusColor: theme.colorScheme.primary.withValues(alpha: .12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Center(
              child: Text(
                option,
                maxLines: 1,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: isSelected
                      ? AppFontWeights.semiBold
                      : AppFontWeights.medium,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
