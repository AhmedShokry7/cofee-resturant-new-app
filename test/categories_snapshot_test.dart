import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/categories_snapshot.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  test('a snapshot round-trips categories, products and bundles', () {
    final snapshot = CategoriesSnapshot(
      categories: const [
        CategoryModel(
          icon: Icons.local_cafe,
          id: 'c1',
          slug: 'hot',
          nameAr: 'ساخن',
          nameEn: 'Hot',
          sortOrder: 2,
        ),
      ],
      products: [
        ProductModel(
          id: 'p1',
          price: 20,
          image: 'https://img.test/p1.png',
          nameEn: 'Latte',
          nameAr: 'لاتيه',
          allergens: const ['milk'],
          imageUrls: const ['https://img.test/a,b.png'],
        ),
      ],
      bundles: [
        BundleModel(
          id: 'b1',
          title: 'Legacy title',
          subtitle: 'Legacy subtitle',
          productIds: const ['p1'],
          price: 35,
          components: const [
            BundleComponent(productId: 'p1', quantity: 2, nameEn: 'Latte'),
          ],
        ),
      ],
    );

    final restored = CategoriesSnapshot.fromJson(snapshot.toJson());

    expect(restored.categories.single.id, 'c1');
    expect(restored.categories.single.slug, 'hot');
    expect(restored.categories.single.label, 'Hot');
    expect(restored.categories.single.sortOrder, 2);

    expect(restored.products.single.id, 'p1');
    expect(restored.products.single.allergens, ['milk']);
    expect(restored.products.single.imageUrls, ['https://img.test/a,b.png']);

    final bundle = restored.bundles.single;
    expect(bundle.id, 'b1');
    expect(bundle.title, 'Legacy title');
    expect(bundle.subtitle, 'Legacy subtitle');
    expect(bundle.price, 35);
    expect(bundle.productIds, ['p1']);
    expect(bundle.components.single.quantity, 2);
    expect(bundle.components.single.nameEn, 'Latte');
  });

  test('a malformed snapshot throws instead of returning partial data', () {
    expect(
      () => CategoriesSnapshot.fromJson({
        'categories': <Object>[],
        'products': 'not a list',
        'bundles': <Object>[],
      }),
      throwsA(anything),
    );
  });
}
