import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// The question box and the button that sends it.
///
/// It owns its text: the field is cleared the moment the question goes out, so
/// what is on screen is only what the assistant has been asked.
class AssistantInputBar extends StatefulWidget {
  const AssistantInputBar({super.key, required this.onSend});

  final ValueChanged<String> onSend;

  @override
  State<AssistantInputBar> createState() => _AssistantInputBarState();
}

class _AssistantInputBarState extends State<AssistantInputBar> {
  final _controller = NoComposingUnderlineController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    widget.onSend(text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
            controller: _controller,
            onSubmitted: (_) => _send(),
            style: AppFonts.regular14(context)
                .copyWith(color: AppColor.inputTextColor),
            decoration: InputDecoration(
              hintText: S.askAnything,
              hintStyle: AppFonts.regular14(context)
                  .copyWith(color: AppColor.inputTextColor),
              contentPadding: EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              filled: true,
              fillColor: AppColor.lightGreyColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDimensions.buttonRadius),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SizedBox(width: AppSpacing.sm),
        CustomIconButton.filled(
          onPressed: _send,
          tooltip: S.assistantSendMessage,
          style: IconButton.styleFrom(
            backgroundColor: AppColor.primaryColor,
            minimumSize: Size(AppSpacing.xxxl, AppSpacing.xxxl),
            fixedSize: Size(AppSpacing.xxxl, AppSpacing.xxxl),
            padding: EdgeInsets.zero,
          ),
          icon: Icon(
            AppIcons.sent,
            size: AppSizes.px22,
            color: AppColor.whiteColor,
          ),
        ),
      ],
    );
  }
}
