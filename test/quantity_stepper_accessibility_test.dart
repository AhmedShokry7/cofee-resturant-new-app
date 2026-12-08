import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/quantity_stepper.dart';

void main() {
  testWidgets('quantity controls have localized labels and 48dp targets', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: QuantityStepper(
              quantity: 1,
              onIncrement: () {},
              onDecrement: () {},
            ),
          ),
        ),
      ),
    );

    final decrease = find.byTooltip('Decrease quantity');
    final increase = find.byTooltip('Increase quantity');
    expect(decrease, findsOneWidget);
    expect(increase, findsOneWidget);
    for (final target in [decrease, increase]) {
      final size = tester.getSize(target);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }

    AppLocale.instance.debugSet(AppLanguage.arabic);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: QuantityStepper(
              quantity: 1,
              onIncrement: () {},
              onDecrement: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.byTooltip('تقليل الكمية'), findsOneWidget);
    expect(find.byTooltip('زيادة الكمية'), findsOneWidget);
  });
}
