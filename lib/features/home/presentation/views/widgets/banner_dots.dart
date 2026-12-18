import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class BannerDots extends StatelessWidget {
  const BannerDots({super.key, required this.count, required this.current});

  final int count;
  final int current;

  /// نقاط دائرية فاتحة والدائرة النشطة بيضاوية خضراء أطول منها:
  /// شكل مؤشر موضع البانر المعتمد، ويتحرك النشط بعرضه بحركة الصفحة.
  /// ارتفاعها أقل بنصف بكسل من مقاس الدائرة القياسي وعرضها أوسع قليلًا
  /// منه لتأتي بيضاوية مسطحة كالشكل المرجعي.
  static const double _dotHeight = AppSizes.px7_5;
  static const double _dotWidth = AppSizes.px10;
  static const double _activeWidth = AppSizes.px20;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        final isActive = index == current;
        return AnimatedContainer(
          duration: MotionTokens.contentMorph,
          curve: MotionTokens.entranceCurve,
          margin: const EdgeInsets.symmetric(horizontal: AppSizes.px1_5),
          height: _dotHeight,
          width: isActive ? _activeWidth : _dotWidth,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            color: isActive ? AppColor.primaryColor : AppColor.borderColor,
          ),
        );
      }),
    );
  }
}
