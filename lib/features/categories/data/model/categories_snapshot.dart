import 'package:new_coffee/features/categories/data/model/category_model.dart';

/// The public category labels the Categories page can show while offline.
///
/// This is a presentation cache only. Products, bundle prices, discounts, and
/// branch availability are intentionally excluded and must be re-read from
/// Supabase before the page presents them.
class CategoriesSnapshot {
  const CategoriesSnapshot({
    required this.categories,
    this.hadLegacyCommercialData = false,
  });

  final List<CategoryModel> categories;

  /// True when the value came from the previous cache format, which persisted
  /// products and bundles beside category labels.
  final bool hadLegacyCommercialData;

  Map<String, dynamic> toJson() => {
    'categories': [for (final category in categories) category.toJson()],
  };

  /// Older cache payloads also contained products and bundles. Ignore those
  /// keys so the upgrade can reuse category labels without serving their
  /// potentially stale commercial values.
  factory CategoriesSnapshot.fromJson(Object? json) {
    final map = json as Map<String, dynamic>;
    return CategoriesSnapshot(
      categories: [
        for (final category in map['categories'] as List)
          CategoryModel.fromJson(Map<String, dynamic>.from(category as Map)),
      ],
      hadLegacyCommercialData:
          map.containsKey('products') || map.containsKey('bundles'),
    );
  }
}
