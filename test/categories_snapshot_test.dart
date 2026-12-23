import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/categories/data/model/categories_snapshot.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  test('a snapshot stores only public category presentation data', () {
    final legacyPayload = <String, dynamic>{
      'categories': [
        const CategoryModel(
          icon: Icons.local_cafe,
          id: 'c1',
          slug: 'hot',
          nameAr: 'ساخن',
          nameEn: 'Hot',
          sortOrder: 2,
        ).toJson(),
      ],
      // Earlier cache versions included these commercial records. The new
      // reader must ignore them and every new write must omit them.
      'products': [
        {'id': 'p1', 'price': 20, 'discount_percentage': 50},
      ],
      'bundles': [
        {'id': 'b1', 'bundle_price': 35},
      ],
    };

    final restored = CategoriesSnapshot.fromJson(legacyPayload);
    final written = restored.toJson();

    expect(restored.categories.single.id, 'c1');
    expect(restored.categories.single.slug, 'hot');
    expect(restored.categories.single.label, 'Hot');
    expect(restored.categories.single.sortOrder, 2);
    expect(restored.hadLegacyCommercialData, isTrue);
    expect(written.keys, ['categories']);
    expect(written.containsKey('products'), isFalse);
    expect(written.containsKey('bundles'), isFalse);
  });

  test(
    'a malformed category snapshot throws instead of returning partial data',
    () {
      expect(
        () => CategoriesSnapshot.fromJson({'categories': 'not a list'}),
        throwsA(anything),
      );
    },
  );
}
