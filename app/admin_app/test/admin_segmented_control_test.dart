import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/shared/widgets/admin_segmented_control.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('selected option is exposed as a semantic button', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminSegmentedControl(
            options: const ['Compact', 'Standard'],
            selected: 'Standard',
            onChanged: (_) {},
          ),
        ),
      ),
    );

    final semantics = tester.getSemantics(find.text('Standard'));
    expect(semantics.flagsCollection.isButton, isTrue);
    expect(semantics.flagsCollection.isSelected.value, 1);
  });

  testWidgets('segmented control height follows density and touch minimum', (
    tester,
  ) async {
    for (final density in AppDensity.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeClass.light(density: density),
          home: Scaffold(
            body: AdminSegmentedControl(
              options: const ['Compact', 'Standard'],
              selected: 'Standard',
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final expected =
          defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.fuchsia
          ? density.filterChipHeight < density.touchTargetMin
                ? density.touchTargetMin
                : density.filterChipHeight
          : density.filterChipHeight;
      expect(
        tester.getSize(find.byType(AdminSegmentedControl)).height,
        expected,
      );
    }
  });
}
