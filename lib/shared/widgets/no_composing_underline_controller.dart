import 'package:flutter/widgets.dart';

/// Keeps the platform IME composing range intact while avoiding Flutter's
/// default underline for that temporary range.
///
/// This changes only how the active text is painted. The keyboard still owns
/// composition, autocorrect, and suggestion state, which is important for
/// Arabic and other multi-stage input methods.
class NoComposingUnderlineController extends TextEditingController {
  NoComposingUnderlineController({super.text});

  NoComposingUnderlineController.fromValue([super.value]) : super.fromValue();

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) =>
      super.buildTextSpan(context: context, style: style, withComposing: false);
}
