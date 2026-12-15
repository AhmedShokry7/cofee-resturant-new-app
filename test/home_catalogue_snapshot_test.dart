import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/data/model/home_catalogue_snapshot.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

void main() {
  test(
    'restores safe public Home presentation and excludes financial rows',
    () {
      final source = HomeCatalogueSnapshot(
        banners: const [
          BannerModel(id: 'hero', image: 'https://img/banner.webp'),
        ],
        categories: const [
          CategoryModel(id: 'coffee', nameEn: 'Coffee', icon: AppIcons.coffee),
        ],
        products: [
          HomeProductPresentation.fromProduct(
            const ProductModel(
              id: 'latte',
              name: 'Latte',
              price: 25,
              image: 'latte.webp',
            ),
          ),
        ],
        bundles: [
          HomeBundlePresentation.fromBundle(
            const BundleModel(
              id: 'duo',
              productIds: ['latte'],
              price: 50,
              components: [BundleComponent(productId: 'latte', quantity: 2)],
            ),
          ),
        ],
      );

      final json = source.toJson();
      final decoded = HomeCatalogueSnapshot.fromJson(json);

      expect(decoded.banners.single.id, 'hero');
      expect(decoded.categories.single.nameEn, 'Coffee');
      expect(decoded.products.single.toCardModel().id, 'latte');
      expect(decoded.bundles.single.toCardModel().presentationOnly, isTrue);
      expect(decoded.products.single.toJson(), isNot(contains('price')));
      expect(decoded.bundles.single.toJson(), isNot(contains('bundle_price')));
      expect(decoded.bundles.single.toJson(), isNot(contains('available')));
    },
  );
}
