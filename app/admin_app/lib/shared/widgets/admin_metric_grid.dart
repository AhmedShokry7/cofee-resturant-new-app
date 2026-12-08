import 'package:material_ui/material_ui.dart';

/// شبكة بطاقات المقاييس أعلى صفحات الأدمن.
///
/// تتدرج الشبكة من عمود واحد للهاتف الصغير إلى أربعة أعمدة للمساحة الواسعة؛
/// المقاس الفعلي لمحتوى الصفحة هو ما يحدد عددها، لا عرض النافذة وحده.
class AdminMetricGrid extends StatelessWidget {
  const AdminMetricGrid({
    super.key,
    required this.children,
    this.extraWideColumns,
    this.extraWideMinWidth = 1280,
  });

  final List<Widget> children;

  /// Optional column count for very wide content, applied from
  /// [extraWideMinWidth] upward. Other tiers keep their default layout.
  final int? extraWideColumns;
  final double extraWideMinWidth;

  static const double _spacing = 13;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= extraWideMinWidth && extraWideColumns != null
            ? extraWideColumns!
            : width >= 1080
            ? 4
            : width >= 480
            ? 2
            : 1;
        final cardWidth = (width - _spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: _spacing,
          runSpacing: _spacing,
          children: [
            for (final child in children)
              SizedBox(width: cardWidth, child: child),
          ],
        );
      },
    );
  }
}
