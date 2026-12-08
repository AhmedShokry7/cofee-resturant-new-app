import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/assistant/presentation/views/widgets/assistant_bubbles.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('typing state announces a localized live status', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AssistantTypingBubble())),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final status = tester.getSemantics(
      find.bySemanticsLabel(S.assistantThinking),
    );
    expect(status.getSemanticsData().label, S.assistantThinking);
    expect(status.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
    semantics.dispose();
  });

  testWidgets('reduced motion keeps a static status and disposes cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: AssistantTypingBubble()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.bySemanticsLabel(S.assistantThinking), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('published reduced motion keeps the typing indicator static', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DesignMotionScope(
          preset: DesignMotionPreset.reduced,
          child: Scaffold(body: AssistantTypingBubble()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));

    expect(find.bySemanticsLabel(S.assistantThinking), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'mounted typing pulse retimes and stops when its preset changes',
    (tester) async {
      final preset = ValueNotifier(DesignMotionPreset.standard);
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<DesignMotionPreset>(
            valueListenable: preset,
            builder: (context, value, _) => DesignMotionScope(
              preset: value,
              child: const Scaffold(body: AssistantTypingBubble()),
            ),
          ),
        ),
      );

      final pulse = find.descendant(
        of: find.byType(AssistantTypingBubble),
        matching: find.byType(AnimatedBuilder),
      );
      final controller =
          tester.widget<AnimatedBuilder>(pulse).animation
              as AnimationController;
      expect(controller.duration, MotionTokens.assistantTypingCycle);
      expect(controller.isAnimating, isTrue);

      preset.value = DesignMotionPreset.expressive;
      await tester.pump();
      expect(
        controller.duration,
        MotionTokens.forPreset(
          MotionTokens.assistantTypingCycle,
          DesignMotionPreset.expressive,
        ),
      );
      expect(controller.isAnimating, isTrue);

      preset.value = DesignMotionPreset.reduced;
      await tester.pump();
      expect(controller.isAnimating, isFalse);
      preset.dispose();
    },
  );
}
