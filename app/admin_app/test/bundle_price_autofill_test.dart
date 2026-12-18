import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_product.dart';
import 'package:admin_app/features/bundles/domain/entities/admin_bundle.dart';
import 'package:admin_app/features/bundles/presentation/widgets/bundle_data_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final products = [
    const AdminProduct(
      id: 'coffee-1',
      nameAr: 'قهوة اليوم',
      nameEn: 'Daily coffee',
      sku: 'COF-1',
      slug: 'daily-coffee',
      basePrice: 12,
    ),
    const AdminProduct(
      id: 'coffee-2',
      nameAr: 'لاتيه',
      nameEn: 'Latte',
      sku: 'COF-2',
      slug: 'latte',
      basePrice: 8.5,
    ),
    const AdminProduct(
      id: 'coffee-3',
      nameAr: 'إسبريسو',
      nameEn: 'Espresso',
      sku: 'COF-3',
      slug: 'espresso',
      basePrice: 6,
    ),
  ];

  Future<void> openDialog(
    WidgetTester tester, {
    AdminBundle? initialBundle,
    required Future<void> Function(AdminBundle bundle) onSave,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => BundleDataDialog(
                  products: products,
                  initialBundle: initialBundle,
                  onSave: onSave,
                ),
              ),
              child: const Text('Open bundle'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open bundle'));
    await tester.pumpAndSettle();
  }

  Future<void> addProduct(WidgetTester tester, String name) async {
    final addButton = find.text(S.addComponent);
    await tester.ensureVisible(addButton);
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).first);
    await tester.pumpAndSettle();
  }

  final Finder priceField = find.byWidgetPredicate(
    (widget) =>
        widget is TextField && widget.decoration?.labelText == S.bundlePrice,
  );

  testWidgets('new bundle price tracks product total until edited manually', (
    tester,
  ) async {
    await openDialog(tester, onSave: (_) async {});
    expect(tester.widget<TextField>(priceField).controller!.text, isEmpty);

    await addProduct(tester, 'Daily coffee');
    expect(tester.widget<TextField>(priceField).controller!.text, '12.00');
    expect(find.text(S.bundlePriceAutoHint), findsOneWidget);

    await addProduct(tester, 'Latte');
    expect(tester.widget<TextField>(priceField).controller!.text, '20.50');

    await tester.enterText(priceField, '15');
    await tester.pump();
    await addProduct(tester, 'Espresso');

    expect(tester.widget<TextField>(priceField).controller!.text, '15');
    expect(find.text(S.bundlePriceManualHint), findsOneWidget);
  });

  testWidgets(
    'automatic mode persists as null and a stored price stays manual',
    (tester) async {
      AdminBundle? saved;
      await openDialog(tester, onSave: (bundle) async => saved = bundle);
      await addProduct(tester, 'Daily coffee');
      final nameField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == '${S.name} (${S.arabicLabel}) *',
      );
      await tester.ensureVisible(nameField);
      await tester.enterText(nameField, 'باقة');
      await tester.ensureVisible(find.text(S.save));
      await tester.tap(find.text(S.save));
      await tester.pumpAndSettle();
      expect(saved?.bundlePrice, isNull);

      await openDialog(
        tester,
        initialBundle: AdminBundle(
          id: 'bundle-1',
          nameAr: 'باقة',
          nameEn: 'Bundle',
          bundlePrice: 12,
          components: const [
            AdminBundleComponent(
              productId: 'coffee-1',
              quantity: 1,
              nameAr: 'قهوة اليوم',
              nameEn: 'Daily coffee',
              basePrice: 12,
            ),
          ],
        ),
        onSave: (bundle) async => saved = bundle,
      );
      expect(find.text(S.bundlePriceManualHint), findsOneWidget);
      await addProduct(tester, 'Latte');
      expect(tester.widget<TextField>(priceField).controller!.text, '12.0');
      await tester.ensureVisible(find.text(S.save));
      await tester.tap(find.text(S.save));
      await tester.pumpAndSettle();
      expect(saved?.bundlePrice, 12);
    },
  );
}
