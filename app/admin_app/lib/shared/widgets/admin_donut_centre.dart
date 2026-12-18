import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

/// الرقم وتسميته في فتحة الدونات.
///
/// المركز يُركَّب فوق الحلقة لا داخلها: النسب تُقرأ من الزوايا، والرقم وحده
/// يقول «من أي مجموع» — والتسمية تجيب عن سؤال «مجموع ماذا؟» قبل أن يظنّ
/// القارئ أن الرقم مالٌ وهو عدد طلبات.
class AdminDonutCentre extends StatelessWidget {
  const AdminDonutCentre({
    super.key,
    required this.value,
    this.label,
    this.valueFontSize = AppFontSizes.size18,
    this.labelFontSize = AppFontSizes.size9,
  });

  /// الرقم المطبوع في الوسط، جاهزًا للنص كما اختارته الصفحة.
  final String value;

  /// معناه تحت الرقم، ويُسقط السطر كله حين لا معنى مُرسل.
  final String? label;

  final double valueFontSize;
  final double labelFontSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          style: TextStyle(
            color: adminHeadingColor(theme),
            fontSize: valueFontSize,
            fontWeight: AppFontWeights.semiBold,
            height: AppTextHeights.line1_2,
          ),
        ),
        if (label != null)
          Text(
            label!,
            maxLines: 1,
            style: TextStyle(
              color: adminMutedColor(theme),
              fontSize: labelFontSize,
              height: AppTextHeights.line1_3,
            ),
          ),
      ],
    );
  }
}
