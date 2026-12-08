import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/admin_density_theme.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/admin_toolbar.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

/// زر التصفية الموحّد في صفحات الأدمن: سطح شريط الأدوات المسمّى «تصفية»
/// يفتح قائمة خيارات عليها علامة اختيار للخيار المعتمد، ويجاوره زر مسح
/// بينما التصفية فعّالة. هذا هو الزر نفسه الذي تستخدمه شريطيات الأدلة
/// (الطلبات والعملاء والتدقيق)، فصفحات الميزات التي تحتاج تصفية وحدها
/// تستعيره من هنا بدل أن تعيد رسمه.
class AdminFilterButton<T> extends StatelessWidget {
  const AdminFilterButton({
    super.key,
    required this.filter,
    required this.options,
    required this.optionLabel,
    required this.onFilterChanged,
    this.filterLabel,
    this.buttonLabel,
    this.buttonIcon = AppIcons.filter,
    this.allLabel,
    this.allValue,
    this.hasActiveFilter = false,
    this.onClearFilter,
  });

  /// القيمة المعتمدة حاليًا من [options] (أو [allValue] حين لا تصفية).
  final T filter;

  /// الخيارات المتاحة، بلا خيار «الكل» — هو يُضاف تلقائيًا عند تمرير
  /// [allLabel] و[allValue].
  final List<T> options;

  /// اسم الخيار كما يُقرأ في القائمة.
  final String Function(T option) optionLabel;

  /// ما يُنفَّذ عند اختيار خيار، بما فيه خيار «الكل».
  final ValueChanged<T> onFilterChanged;

  /// تلميح الزر لقارئ الشاشة؛ يقصور على «تصفية».
  final String? filterLabel;

  /// نص سطح الزر؛ يقصور على «تصفية». صفحات المدة (شهر وسنة) تعرض
  /// قيمتها الحالية هنا.
  final String? buttonLabel;

  /// أيقونة سطح الزر؛ تقصور على أيقونة التصفية.
  final IconData buttonIcon;

  /// اسم خيار «الكل» في صدر القائمة، مع قيمته في [allValue] — وقد تكون
  /// القيمة نفسها `null` حين يعني «الكل» بلا تصفية.
  final String? allLabel;
  final T? allValue;

  /// هل التصفية فعّالة الآن؟ يحلوّن سطح الزر بلون التمييز ويُظهر زر المسح.
  final bool hasActiveFilter;

  /// ما يُنفَّذ عند مسح التصفية. يُترك فارغًا في المرشِّحات التي لا تُمسح
  /// (كاختيار الشهر في مسير الرواتب).
  final VoidCallback? onClearFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final density = AdminDensityTheme.of(context);
    final target = density.iconButtonExtentFor(defaultTargetPlatform);
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _filterButton(),
        if (hasActiveFilter && onClearFilter != null)
          IconButton(
            tooltip: S.clearFilters,
            onPressed: onClearFilter,
            constraints: BoxConstraints.tightFor(width: target, height: target),
            style: IconButton.styleFrom(padding: EdgeInsets.zero),
            icon: AppIcon(
              AppIcons.cancel01,
              size: AppSizes.px16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }

  Widget _filterButton() => PopupMenuButton<T>(
    tooltip: filterLabel ?? S.filterAction,
    onSelected: onFilterChanged,
    itemBuilder: (context) => [
      if (allLabel != null)
        _entry(context, allValue as T, allLabel!, filter == allValue),
      for (final option in options)
        _entry(context, option, optionLabel(option), option == filter),
    ],
    child: AdminToolbarSurface(
      label: buttonLabel ?? S.filterAction,
      icon: buttonIcon,
      active: hasActiveFilter,
    ),
  );

  PopupMenuItem<T> _entry(
    BuildContext context,
    T value,
    String label,
    bool selected,
  ) => PopupMenuItem<T>(
    value: value,
    child: Row(
      children: [
        SizedBox(
          width: AppSizes.px18,
          child: selected
              ? AppIcon(
                  AppIcons.tick01,
                  size: AppSizes.px16,
                  color: Theme.of(context).colorScheme.primary,
                )
              : null,
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      ],
    ),
  );
}
