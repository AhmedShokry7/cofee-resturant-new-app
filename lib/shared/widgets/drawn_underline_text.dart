import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// نص تحته خط مرسوم مستقل بمسافة محسوبة ثابتة بين النص والخط
/// ([AppSizes.px1_5]) وسمك خط ([AppSizes.px1])، لا خطية نص افتراضية
/// ملاصقة له — بنفس المسافة تمامًا في زرار «عرض الكل» بالرئيسية، حتى
/// تكون كل الأزرار ذات الخط تحت نصها على إيقاع واحد مرئي.
///
/// الخط بلون النص نفسه ([TextStyle.color])، والعرض بعرض النص كاملًا
/// بـ [IntrinsicWidth]، والنص سطر واحد لا يلتف. موضع الزر والضغط
/// واتساع منطقة اللمس يبقى على المستدعي كما كان.
class DrawnUnderlineText extends StatelessWidget {
  const DrawnUnderlineText({
    super.key,
    required this.text,
    required this.style,
  });

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: style, maxLines: 1, softWrap: false),
          const SizedBox(height: AppSizes.px1_5),
          Container(
            height: AppSizes.px1,
            color: style.color ?? AppColor.greyColor,
          ),
        ],
      ),
    );
  }
}
