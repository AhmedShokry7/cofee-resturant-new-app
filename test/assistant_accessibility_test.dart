import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/assistant/presentation/views/widgets/assistant_input_bar.dart';

void main() {
  test(
    'assistant feedback strings are localized in both supported languages',
    () {
      AppLocale.instance.debugSet(AppLanguage.english);
      expect(S.assistantFeedbackDialogTitle, 'What should be corrected?');
      expect(S.assistantFeedbackDialogHint, 'Add a correction, or skip');
      expect(S.assistantFeedbackSkip, 'Skip');
      expect(S.assistantFeedbackSubmit, 'Send');

      AppLocale.instance.debugSet(AppLanguage.arabic);
      expect(S.assistantFeedbackDialogTitle, 'ما الذي يحتاج إلى تصحيح؟');
      expect(S.assistantFeedbackDialogHint, 'اكتب التصحيح إن رغبت، أو تخطَّ');
      expect(S.assistantFeedbackSkip, 'تخطَّ');
      expect(S.assistantFeedbackSubmit, 'إرسال');
    },
  );

  testWidgets('assistant send control is a named semantic button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    String? sentMessage;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssistantInputBar(onSend: (message) => sentMessage = message),
        ),
      ),
    );

    final sendButton = find.byTooltip(S.assistantSendMessage);
    expect(sendButton, findsOneWidget);
    final semanticsData = tester.getSemantics(sendButton).getSemanticsData();
    expect(semanticsData.tooltip, S.assistantSendMessage);
    expect(semanticsData.flagsCollection.isButton, isTrue);
    expect(semanticsData.hasAction(SemanticsAction.tap), isTrue);

    await tester.enterText(find.byType(TextField), '  مرحباً  ');
    await tester.tap(sendButton);
    expect(sentMessage, '  مرحباً  ');
    semantics.dispose();
  });
}
