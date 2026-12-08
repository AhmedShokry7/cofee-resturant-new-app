import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ghem_sohob_design_catalog/v3_fonts.dart';
import 'package:ghem_sohob_design_catalog/v3_studio.dart';

void main() {
  setUpAll(loadV3AppFonts);

  testWidgets('live M3 gallery opens its dialog and bottom sheet', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const V3Studio(initialTab: V3StudioTab.m3Components),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel order?'), findsOneWidget);
    expect(find.text('Keep order'), findsOneWidget);

    await tester.tap(find.text('Keep order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Material bottom sheet'), findsOneWidget);
  });
}
