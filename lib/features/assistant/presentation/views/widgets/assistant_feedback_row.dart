import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/assistant/data/model/chat_message.dart';
import 'package:new_coffee/features/assistant/presentation/manager/assistant/assistant_cubit.dart';

/// The two votes under an answer, and the reason the assistant learns.
///
/// One vote per answer: once it is given the buttons stop answering, because a
/// second tap would be a different opinion than the customer had.
class AssistantFeedbackRow extends StatelessWidget {
  const AssistantFeedbackRow({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AssistantCubit>();
    final open = message.feedback == null;
    return Padding(
      padding: EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          CustomIconButton(
            onPressed: open ? () => cubit.giveFeedback(message.id, true) : null,
            tooltip: S.assistantFeedbackPositive,
            icon: Icon(
              AppIcons.thumbsUp,
              size: AppSizes.px18,
              color: message.feedback == 1
                  ? AppColor.primaryColor
                  : AppColor.greyColor,
            ),
          ),
          CustomIconButton(
            onPressed: open ? () => _rateDown(context, cubit) : null,
            tooltip: S.assistantFeedbackNegative,
            icon: Icon(
              AppIcons.thumbsDown,
              size: AppSizes.px18,
              color: message.feedback == -1
                  ? AppColor.primaryColor
                  : AppColor.greyColor,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _rateDown(BuildContext context, AssistantCubit cubit) async {
    final controller = NoComposingUnderlineController();
    final correction = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.assistantFeedbackDialogTitle),
        content: TextField(
          spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
          controller: controller,
          autofocus: true,
          maxLength: 500,
          maxLines: 3,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppColor.inputTextColor),
          decoration: InputDecoration(hintText: S.assistantFeedbackDialogHint),
        ),
        actions: [
          CustomTextButton(
            onPressed: () => Navigator.of(dialogContext).pop(''),
            child: Text(S.assistantFeedbackSkip),
          ),
          CustomFilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text(S.assistantFeedbackSubmit),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!context.mounted || correction == null) return;
    await cubit.giveFeedback(
      message.id,
      false,
      correction: correction.trim().isEmpty ? null : correction.trim(),
    );
  }
}
