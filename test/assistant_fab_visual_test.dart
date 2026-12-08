import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/assistant/presentation/widgets/assistant_fab.dart';

void main() {
  testWidgets('assistant bot artwork fills the floating action target', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: const Scaffold(floatingActionButton: AssistantFab()),
      ),
    );
    await tester.pump();
    final image = find.byKey(const ValueKey('assistant_fab_image'));
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(AppImages.aiBot),
        tester.element(image),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('screenshots/assistant-fab.png'),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
