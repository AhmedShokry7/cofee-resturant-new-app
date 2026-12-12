import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/on_boarding/data/model/on_boarding_model.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// One slide: its art, its headline and its line of explanation.
class OnBoardingSlide extends StatelessWidget {
  const OnBoardingSlide({super.key, required this.slide});

  final OnBoardingModel slide;

  /// Gap between the art and the headline. The headline is the second thing
  /// the eye lands on, so it sits further away than a spacing step.
  static const double _artGap = 40;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(height: AppSpacing.lg),
        // Lay out the copy first, then let the art use only the remaining
        // finite height. An unbounded image height breaks this flex layout.
        Expanded(
          child: slide.image.startsWith('http')
              ? DbImage(image: slide.image, fit: BoxFit.fill)
              : Image.asset(
                  slide.image,
                  fit: BoxFit.fill,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
        ),
        SizedBox(height: _artGap),
        Text(
          slide.title,
          textAlign: TextAlign.center,
          style: AppFonts.semiBold24(context)
              .copyWith(color: AppColor.primaryColor),
        ),
        SizedBox(height: AppSpacing.xs),
        Text(
          slide.body,
          textAlign: TextAlign.center,
          style: AppFonts.regular16(context)
              .copyWith(color: AppColor.greyColor),
        ),
      ],
    );
  }
}
