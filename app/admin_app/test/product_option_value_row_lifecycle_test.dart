import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/option_groups/domain/entities/admin_product_option_value.dart';
import 'package:admin_app/features/option_groups/presentation/widgets/product_option_value_row.dart';
import 'package:admin_app/shared/widgets/admin_stat_tile.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('rebinds and detaches replaced price controllers', (
    tester,
  ) async {
    final previousController = TextEditingController();
    final currentController = TextEditingController();

    Widget row(TextEditingController controller) => MaterialApp(
      home: Scaffold(
        body: ProductOptionValueRow(
          key: const ValueKey('option-row'),
          value: const AdminProductOptionValue(
            id: 'v1',
            code: 'small',
            nameAr: 'صغير',
            nameEn: 'Small',
            groupDelta: 3,
          ),
          basePrice: 10,
          controller: controller,
          onReset: () {},
        ),
      ),
    );

    await tester.pumpWidget(row(previousController));
    expect(
      tester
          .widget<AdminMoneyText>(
            find.byKey(const ValueKey('product-option-final-v1')),
          )
          .value,
      13,
    );

    await tester.pumpWidget(row(currentController));
    currentController.text = '7';
    await tester.pump();
    expect(
      tester
          .widget<AdminMoneyText>(
            find.byKey(const ValueKey('product-option-final-v1')),
          )
          .value,
      17,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    previousController.text = '5';
    await tester.pump();
    expect(tester.takeException(), isNull);

    previousController.dispose();
    currentController.dispose();
  });
}
