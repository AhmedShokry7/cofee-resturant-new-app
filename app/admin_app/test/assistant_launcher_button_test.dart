import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/admin_assistant/presentation/widgets/assistant_launcher_button.dart';

void main() {
  testWidgets('launcher rotates its hint every two minutes', (tester) async {
    const hints = ['مبيعات اليوم؟', 'ما الطلبات الجديدة؟', 'أفضل المنتجات؟'];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssistantLauncherButton(
            tooltip: 'افتح المساعد الذكي',
            hints: hints,
            onPressed: () {},
          ),
        ),
      ),
    );

    expect(find.text(hints.first), findsOneWidget);

    await tester.pump(const Duration(minutes: 1, seconds: 59));
    expect(find.text(hints.first), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text(hints[1]), findsOneWidget);

    await tester.pump(const Duration(minutes: 2));
    expect(find.text(hints[2]), findsOneWidget);

    await tester.pump(const Duration(minutes: 2));
    expect(find.text(hints.first), findsOneWidget);
  });
}
