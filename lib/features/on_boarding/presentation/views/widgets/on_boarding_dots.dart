import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';

import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// One dot per slide, the current one larger and in the brand colour.
class OnBoardingDots extends StatelessWidget {
  const OnBoardingDots({
    super.key,
    required this.currentPage,
    required this.slideCount,
  });

  /// The slide this dot stands for, zero based.
  final int currentPage;

  /// How many slides there are.
  final int slideCount;

  static const double _activeSize = 10;
  static const double _idleSize = 6;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ...List.generate(slideCount, (index) {
          final isActive = index == currentPage;
          return AnimatedContainer(
            margin: EdgeInsets.only(right: AppSpacing.sm),
            height: (isActive ? _activeSize : _idleSize),
            width: (isActive ? _activeSize : _idleSize),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive
                  ? context.customerPrimary
                  : context.customerOnSurfaceVariant.withValues(
                      alpha: AppOpacity.mutedIcon,
                    ),
            ),
            duration: MotionTokens.contentMorph,
            curve: MotionTokens.entranceCurve,
          );
        }),
      ],
    );
  }
}
