import 'package:new_coffee/core/theme/semantic_colors.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/assistant/data/model/chat_message.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';

/// One line of the chat.
///
/// The customer's line sits on the trailing edge in the brand colour and the
/// assistant's on the leading edge on white, so which side said what is read
/// from the shape of the bubble before the words are.
class AssistantMessageBubble extends StatelessWidget {
  const AssistantMessageBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == MessageRole.user;
    return _AssistantBubbleShell(
      isUser: isUser,
      child: Text(
        message.text,
        style: isUser
            ? AppFonts.regular14(context).copyWith(color: context.customerOnPrimary)
            : AppFonts.regular14(context),
      ),
    );
  }
}

/// The waiting line: the language model is still thinking, and the customer is
/// shown that something is coming instead of that nothing happened.
class AssistantTypingBubble extends StatefulWidget {
  const AssistantTypingBubble({super.key});

  @override
  State<AssistantTypingBubble> createState() => _AssistantTypingBubbleState();
}

class _AssistantTypingBubbleState extends State<AssistantTypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MotionTokens.assistantTypingCycle,
  );
  bool? _reducedMotion;
  DesignMotionPreset? _appliedPreset;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final preset = DesignMotionScope.presetOf(context);
    final reducedMotion = DesignMotionScope.isReduced(context);
    if (_reducedMotion == reducedMotion && _appliedPreset == preset) return;
    _appliedPreset = preset;
    _reducedMotion = reducedMotion;
    if (reducedMotion) {
      _controller.stop();
      _controller.value = 0;
    } else {
      _controller.duration = MotionTokens.forPreset(
        MotionTokens.assistantTypingCycle,
        preset,
      );
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: S.assistantThinking,
      child: ExcludeSemantics(
        child: _AssistantBubbleShell(
          isUser: false,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var index = 0; index < 3; index++) ...[
                  if (index > 0) SizedBox(width: AppSpacing.xxs),
                  Opacity(
                    opacity: _reducedMotion == true
                        ? 0.7
                        : 0.35 +
                              0.65 *
                                  (0.5 +
                                      0.5 *
                                          math.sin(
                                            (_controller.value * 2 * math.pi) -
                                                index * 1.4,
                                          )),
                    child: Container(
                      width: AppSizes.px4,
                      height: AppSizes.px4,
                      decoration: BoxDecoration(
                        color: context.customerPrimary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The two bubbles above, which differ only in colour and side.
class _AssistantBubbleShell extends StatelessWidget {
  const _AssistantBubbleShell({required this.isUser, required this.child});

  final bool isUser;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: isUser
          ? _bubble(context)
          : Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Image.asset(
                  AppImages.aiBot,
                  width: AppSizes.px32,
                  height: AppSizes.px32,
                  fit: BoxFit.contain,
                  semanticLabel: S.assistantTitle,
                ),
                SizedBox(width: AppSpacing.sm),
                Flexible(child: _bubble(context)),
              ],
            ),
    );
  }

  Widget _bubble(BuildContext context) => Container(
    constraints: BoxConstraints(maxWidth: AppDimensions.assistantPanelMaxWidth),
    margin: EdgeInsets.only(bottom: AppSpacing.xs),
    padding: EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    decoration: BoxDecoration(
      color: isUser ? context.customerPrimary : AppColor.cardSurface,
      borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
      border: isUser ? null : Border.all(color: AppColor.borderColor),
    ),
    child: child,
  );
}
