import 'package:new_coffee/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/drawn_underline_text.dart';

/// رابطة إجراء في نهاية عناوين أقسام الرئيسية: بلا أي حدّ خارجي،
/// والخط تحت النص هو ما يحمل دلالة الرابطة بصريًا.
class HomeSectionLink extends StatelessWidget {
  const HomeSectionLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: label,
      child: Material(
        color: AppColor.transparent,
        borderRadius: BorderRadius.circular(AppRadius.r6),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.r6),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.px3,
            ),
            // الخط تحت النص عنصر مرسوم مستقل بمسافة محسوبة من
            // التوكن بينه وبين النص، لا خطية نص افتراضية ملاصقة له.
            child: DrawnUnderlineText(
              text: label,
              style: AppFonts.of(
                context,
                size: AppFontSizes.size11,
                weight: AppFontWeights.medium,
              ).copyWith(color: AppColor.greyColor),
            ),
          ),
        ),
      ),
    );
  }
}
