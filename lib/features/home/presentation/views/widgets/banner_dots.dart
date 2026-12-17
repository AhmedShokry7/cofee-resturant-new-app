import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class BannerDots extends StatelessWidget {
  const BannerDots({super.key, required this.count, required this.current});

  final int count;
  final int current;

  /// Compact rectangular indicators for the banner position.
  static const double _height = 6;
  static const double _width = 12;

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
          height: _height,
          width: _width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizes.px1),
            color: isActive ? context.customerPrimary : AppColor.borderColor,
          ),
        );
      }),
    );
  }
}
