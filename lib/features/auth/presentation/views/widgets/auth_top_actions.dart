import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/drawn_underline_text.dart';

/// Pinned back and skip actions used by the auth forms.
class AuthTopActions extends StatelessWidget {
  const AuthTopActions({super.key, this.onBack, required this.onSkip});

  final VoidCallback? onBack;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          top: AppDimensions.skipInset,
          start: AppDimensions.skipInset,
          end: AppDimensions.skipInset,
        ),
        child: Row(
          children: [
            if (onBack != null)
              AppBackButton(onPressed: onBack)
            else
              SizedBox.square(dimension: AppDimensions.tapTargetMin),
            const Spacer(),
            CustomTextButton(
              onPressed: onSkip,
              style: TextButton.styleFrom(
                minimumSize: Size.square(AppDimensions.tapTargetMin),
              ),
              child: DrawnUnderlineText(
                text: S.skip,
                style: AppFonts.medium14(context).copyWith(
                  color: AppColor.greyColor,
                  height: AppTextHeights.tight,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
