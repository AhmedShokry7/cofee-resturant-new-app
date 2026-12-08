import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_image.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';

void main() {
  const product = ProductModel(
    id: 'product-1',
    name: 'Flat white',
    price: 16,
    image: '',
  );

  testWidgets('product image decode size follows physical display pixels', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(640, 1280);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(320, 640), devicePixelRatio: 2),
          child: const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 120,
              height: 90,
              child: ProductImageView(product: product),
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<DbImage>(find.byType(DbImage));
    expect(image.memCacheWidth, 240);
    expect(image.memCacheHeight, 180);
    expect(image.width, isNull);
    expect(image.height, isNull);
  });

  testWidgets('large desktop product imagery has a bounded decode target', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(5000, 2400);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(2560, 1440),
            devicePixelRatio: 2,
          ),
          child: const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 2400,
              height: 1200,
              child: ProductImageView(product: product),
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<DbImage>(find.byType(DbImage));
    expect(image.memCacheWidth, 2048);
    expect(image.memCacheHeight, 2048);
  });
}
