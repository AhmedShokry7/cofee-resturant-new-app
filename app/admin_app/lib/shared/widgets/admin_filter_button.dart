import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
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
    this.minHeight = AppDimensions.toolbarActionHeight,
    this.clearButtonSize = 32,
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

  /// Minimum popup trigger height. Dense legacy toolbars keep their existing
  /// token; touch-first surfaces can request the platform 48 px target.
  final double minHeight;

  /// Clear action target size for touch-first filters. Dense legacy filters
  /// keep their existing compact target by default.
  final double clearButtonSize;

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
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      _filterButton(),
      if (hasActiveFilter && onClearFilter != null)
        IconButton(
          tooltip: S.clearFilters,
          onPressed: onClearFilter,
          style: IconButton.styleFrom(
            fixedSize: Size(clearButtonSize, clearButtonSize),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: EdgeInsets.zero,
          ),
          icon: const AppIcon(
            AppIcons.cancel01,
            size: 18,
            color: AppColor.adminMuted,
          ),
        ),
    ],
  );

  Widget _filterButton() => PopupMenuButton<T>(
    tooltip: filterLabel ?? S.filterAction,
    onSelected: onFilterChanged,
    itemBuilder: (context) => [
      if (allLabel != null)
        _entry(context, allValue as T, allLabel!, filter == allValue),
      for (final option in options)
        _entry(context, option, optionLabel(option), option == filter),
    ],
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight, minWidth: 48),
      child: AdminToolbarSurface(
        label: buttonLabel ?? S.filterAction,
        icon: buttonIcon,
        active: hasActiveFilter,
      ),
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
              ? const AppIcon(
                  AppIcons.tick01,
                  size: 15,
                  color: AppColor.adminAccent,
                )
              : null,
        ),
        const SizedBox(width: AppSizes.px6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: AppFontSizes.size12,
            ),
          ),
        ),
      ],
    ),
  );
}
