import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

/// The three datasets the Categories page renders, stored as one record.
///
/// They are written and read together so a partially written cache can never
/// be served. A half-filled set would look like an empty category.
class CategoriesSnapshot {
  const CategoriesSnapshot({
    required this.categories,
    required this.products,
    required this.bundles,
  });

  final List<CategoryModel> categories;
  final List<ProductModel> products;
  final List<BundleModel> bundles;

  Map<String, dynamic> toJson() => {
    'categories': [for (final c in categories) c.toJson()],
    'products': [for (final p in products) p.toSnapshot()],
    'bundles': [for (final b in bundles) _bundleToJson(b)],
  };

  /// Throws when any part is malformed. The store treats a throw as a miss.
  factory CategoriesSnapshot.fromJson(Object? json) {
    final map = json as Map<String, dynamic>;
    return CategoriesSnapshot(
      categories: [
        for (final c in map['categories'] as List)
          CategoryModel.fromJson(Map<String, dynamic>.from(c as Map)),
      ],
      products: [
        for (final p in map['products'] as List)
          ProductModel.fromSnapshot(Map<String, dynamic>.from(p as Map)),
      ],
      bundles: [
        for (final b in map['bundles'] as List)
          _bundleFromJson(Map<String, dynamic>.from(b as Map)),
      ],
    );
  }

  /// `BundleModel.toJson` omits `title`, `subtitle` and the components, so
  /// they are added here. Without them a bundle restored from disk would lose
  /// its legacy title and its component list.
  static Map<String, dynamic> _bundleToJson(BundleModel b) => {
    ...b.toJson(),
    'title': b.title,
    'subtitle': b.subtitle,
    'components': [for (final c in b.components) c.toJson()],
  };

  static BundleModel _bundleFromJson(Map<String, dynamic> json) {
    final components = [
      for (final c in json['components'] as List)
        BundleComponent.fromJson(Map<String, dynamic>.from(c as Map)),
    ];
    return BundleModel.fromJson(json, components: components);
  }
}
