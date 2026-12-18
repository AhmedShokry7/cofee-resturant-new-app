import 'package:admin_app/features/admin_assistant/presentation/widgets/admin_assistant_product_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'product chart uses verified rows and reveals the selected sales',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminAssistantProductChart(
              arabic: false,
              products: const [
                {
                  'name_en': 'Latte',
                  'units_sold': 12,
                  'line_sales': 240,
                  'currency_code': 'SAR',
                },
                {
                  'name_en': 'Mocha',
                  'units_sold': 6,
                  'line_sales': 150,
                  'currency_code': 'SAR',
                },
              ],
            ),
          ),
        ),
      );
      expect(find.text('12'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(
        find.textContaining('Latte · Item sales: 240 SAR'),
        findsOneWidget,
      );
      await tester.tap(find.text('Mocha'));
      await tester.pump();
      expect(
        find.textContaining('Mocha · Item sales: 150 SAR'),
        findsOneWidget,
      );
    },
  );

  testWidgets('branch chart keeps each order total in its own currency', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminAssistantProductChart.branchOrders(
            arabic: false,
            products: const [
              {
                'branch_name_en': 'Jeddah',
                'orders': 8,
                'order_total': 190,
                'currency_code': 'SAR',
              },
              {
                'branch_name_en': 'Dubai',
                'orders': 5,
                'order_total': 70,
                'currency_code': 'AED',
              },
            ],
          ),
        ),
      ),
    );
    expect(find.text('Orders by branch'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(
      find.textContaining('Jeddah · Order total: 190 SAR'),
      findsOneWidget,
    );
    await tester.tap(find.text('Dubai'));
    await tester.pump();
    expect(find.textContaining('Dubai · Order total: 70 AED'), findsOneWidget);
  });
}
