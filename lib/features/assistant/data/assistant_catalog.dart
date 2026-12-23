import 'package:new_coffee/features/assistant/data/assistant_snapshot.dart';
import 'package:new_coffee/features/assistant/data/product_knowledge.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

/// Searches product facts from the current repository-backed assistant
/// snapshot. No static product catalogue or recipe data is kept on device.
class AssistantCatalog {
  const AssistantCatalog._();

  /// The snapshot is installed per request, so this cannot leak data across
  /// branches or customer sessions.
  static AssistantCatalog get current => const AssistantCatalog._();

  /// Ingredient IDs mentioned anywhere in [query] (whole words).
  Set<String> detectIngredients(String query) =>
      IngredientLexicon.detect(query);

  /// Whether a current Supabase product row contains any requested term in
  /// its database-provided description/name or explicit allergen labels.
  bool productMatchesIngredients(ProductModel product, Set<String> terms) {
    if (terms.isEmpty) return false;
    final productWords = IngredientLexicon.detect(
      [
        product.nameAr ?? '',
        product.nameEn ?? '',
        product.categoryAr ?? '',
        product.categoryEn ?? '',
        product.descriptionAr ?? '',
        product.descriptionEn ?? '',
        product.name,
        product.description,
        product.allergens.join(' '),
      ].join(' '),
    );
    for (final allergen in product.allergens) {
      final canonical = IngredientLexicon.canonicalize(allergen);
      if (canonical != null) productWords.add(canonical);
    }
    return productWords.intersection(terms).isNotEmpty;
  }

  /// Products ranked by how many requested terms their current database row
  /// explicitly describes. An unmatched request is unknown, not proof that the
  /// ingredient is absent from the shop.
  List<ProductModel> matchByIngredients(
    Set<String> ingredients, {
    Set<String> excludeIds = const {},
    int limit = 3,
  }) {
    if (ingredients.isEmpty) return const [];
    final scored = <MapEntry<ProductModel, int>>[];
    for (final product in AssistantSnapshot.current.products) {
      if (excludeIds.contains(product.id)) continue;
      final count = ingredients
          .where((term) => productMatchesIngredients(product, {term}))
          .length;
      if (count > 0) scored.add(MapEntry(product, count));
    }
    scored.sort((a, b) => b.value.compareTo(a.value));
    return scored.take(limit).map((entry) => entry.key).toList();
  }
}
