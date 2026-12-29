import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// The app-shell exit prompt. Button layout is isolated here so the shared
/// button components and other confirmation dialogs keep their current style.
class ExitConfirmationDialog extends StatelessWidget {
  const ExitConfirmationDialog({
    super.key,
    required this.isArabic,
    required this.onStay,
    required this.onExit,
  });

  final bool isArabic;
  final VoidCallback onStay;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: const Icon(AppIcons.logout),
    title: Text(isArabic ? 'الخروج من التطبيق' : 'Exit the app?'),
    content: Text(
      isArabic
          ? 'هل تريد إغلاق التطبيق الآن؟'
          : 'Would you like to close the app now?',
    ),
    actions: [
      SizedBox(
        height: AppSizes.px56,
        child: Row(
          children: [
            Expanded(child: _stayAction(context)),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: _exitAction()),
          ],
        ),
      ),
    ],
  );

  Widget _stayAction(BuildContext context) => SizedBox(
    height: AppSizes.px48,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppDimensions.buttonRadius),
        border: Border.all(color: AppColor.primaryColor, width: AppSizes.px1_5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.px2_5),
        child: Center(
          child: SizedBox(
            width: double.infinity,
            height: AppSizes.px48,
            child: CustomTextButton(
              key: const Key('exit_dialog_stay'),
              onPressed: onStay,
              child: Text(isArabic ? 'البقاء' : 'Stay'),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _exitAction() => Padding(
    // Match the Stay button's inner width after its outline and inset, while
    // keeping Exit itself free of an outer frame.
    padding: const EdgeInsets.symmetric(horizontal: AppSizes.px2_5),
    child: Center(
      child: SizedBox(
        width: double.infinity,
        height: AppSizes.px48,
        child: CustomBtn(
          key: const Key('exit_dialog_exit'),
          width: double.infinity,
          height: AppSizes.px48,
          text: isArabic ? 'خروج' : 'Exit',
          onPressed: onExit,
          borderRadius: AppDimensions.buttonRadius,
        ),
      ),
    ),
  );
}
