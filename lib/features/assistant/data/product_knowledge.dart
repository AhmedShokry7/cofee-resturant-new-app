import 'package:new_coffee/features/assistant/data/assistant_language.dart';

/// Customer vocabulary for searching product descriptions and the verified
/// allergen labels returned with each Supabase catalogue row.
///
/// This file contains language aliases only. It deliberately contains no
/// product IDs, recipes, or claims about what the shop sells.
class IngredientLexicon {
  const IngredientLexicon._();

  static const Map<String, String> words = {
    'شوكولاته': 'chocolate',
    'شيكولاته': 'chocolate',
    'شوكولا': 'chocolate',
    'شوكليت': 'chocolate',
    'كاكاو': 'cocoa',
    'شوكو': 'chocolate',
    'chocolate': 'chocolate',
    'choco': 'chocolate',
    'cocoa': 'cocoa',
    'كريمه': 'cream',
    'كريمة': 'cream',
    'كريم': 'cream',
    'قشطه': 'cream',
    'قشطة': 'cream',
    'ويب كريم': 'cream',
    'cream': 'cream',
    'whipped cream': 'cream',
    'nuts': 'nuts',
    'tree nuts': 'nuts',
    'peanuts': 'nuts',
    'groundnuts': 'nuts',
    'مكسرات': 'nuts',
    'مكسره': 'nuts',
    'بندق': 'nuts',
    'لوز': 'nuts',
    'كاجو': 'nuts',
    'فول سوداني': 'nuts',
    'فستق': 'pistachio',
    'fistq': 'pistachio',
    'pistachio': 'pistachio',
    'حليب': 'milk',
    'لبن': 'milk',
    'milk': 'milk',
    'dairy': 'milk',
    'لبن مكثف': 'condensed_milk',
    'حليب مكثف': 'condensed_milk',
    'condensed milk': 'condensed_milk',
    'تلج': 'ice',
    'ثلج': 'ice',
    'ايس': 'ice',
    'ice': 'ice',
    'ايس كريم': 'ice_cream',
    'ice cream': 'ice_cream',
    'بن': 'espresso',
    'قهوه': 'espresso',
    'اسبريسو': 'espresso',
    'espresso': 'espresso',
    'نسكافيه': 'espresso',
    'ميه': 'water',
    'مياه': 'water',
    'ماء': 'water',
    'water': 'water',
    'رغوه': 'foam',
    'فوم': 'foam',
    'foam': 'foam',
    'شاي': 'tea',
    'تشاي': 'tea',
    'tea': 'tea',
    'زنجبيل': 'ginger',
    'جنزبيل': 'ginger',
    'ginger': 'ginger',
    'هيل': 'cardamom',
    'حبهان': 'cardamom',
    'cardamom': 'cardamom',
    'بهارات': 'spices',
    'توابل': 'spices',
    'spices': 'spices',
    'قرفه': 'cinnamon',
    'cinnamon': 'cinnamon',
    'جبنه': 'cheese',
    'جبن': 'cheese',
    'cheese': 'cheese',
    'بسكوت': 'biscuit',
    'biscuit': 'biscuit',
    'سكر': 'sugar',
    'sugar': 'sugar',
    'بيض': 'egg',
    'egg': 'egg',
    'دقيق': 'flour',
    'flour': 'flour',
    'wheat': 'flour',
    'gluten': 'gluten',
    'غلوتين': 'gluten',
    'soy': 'soy',
    'صويا': 'soy',
    'sesame': 'sesame',
    'سمسم': 'sesame',
    'زبده': 'butter',
    'butter': 'butter',
    'فانيليا': 'vanilla',
    'vanilla': 'vanilla',
    'كراميل': 'caramel',
    'كرميله': 'caramel',
    'caramel': 'caramel',
    'فراوله': 'strawberry',
    'فراولة': 'strawberry',
    'strawberry': 'strawberry',
    'موز': 'banana',
    'banana': 'banana',
    'مانجو': 'mango',
    'مانجا': 'mango',
    'mango': 'mango',
    'جليز': 'glaze',
    'glaze': 'glaze',
    'صودا': 'soda',
    'soda': 'soda',
  };

  static const Map<String, String> labelsAr = {
    'chocolate': 'شوكولاتة',
    'cocoa': 'كاكاو',
    'cream': 'كريمة',
    'milk': 'لبن',
    'ice': 'ثلج',
    'ice_cream': 'آيس كريم',
    'espresso': 'إسبريسو',
    'water': 'مياه',
    'foam': 'رغوة',
    'tea': 'شاي',
    'ginger': 'زنجبيل',
    'cardamom': 'هيل',
    'spices': 'بهارات',
    'cinnamon': 'قرفة',
    'cheese': 'جبنة',
    'biscuit': 'بسكويت',
    'sugar': 'سكر',
    'egg': 'بيض',
    'flour': 'دقيق',
    'butter': 'زبد',
    'vanilla': 'فانيليا',
    'caramel': 'كراميل',
    'strawberry': 'فراولة',
    'banana': 'موز',
    'mango': 'مانجو',
    'glaze': 'التغطية',
    'soda': 'صودا',
    'nuts': 'مكسرات',
    'pistachio': 'فستق',
    'condensed_milk': 'لبن مكثف',
    'gluten': 'الغلوتين',
    'soy': 'الصويا',
    'sesame': 'السمسم',
  };

  /// Canonicalizes one backend allergen value when it matches a known label.
  static String? canonicalize(String value) {
    final normalized = normalizeText(value);
    for (final entry in words.entries) {
      if (normalizeText(entry.key) == normalized) return entry.value;
    }
    return null;
  }

  /// Ingredient IDs mentioned anywhere in [query] (whole words).
  static Set<String> detect(String query) {
    final normalized = normalizeText(query);
    if (normalized.isEmpty) return {};
    final found = <String>{};
    for (final entry in words.entries) {
      final word = normalizeText(entry.key);
      if (word.length < 3) continue;
      var index = normalized.indexOf(word);
      while (index >= 0) {
        if (_wholeWord(normalized, index, word.length)) {
          found.add(entry.value);
          break;
        }
        index = normalized.indexOf(word, index + 1);
      }
    }
    return found;
  }

  static String label(String ingredient, {required bool arabic}) =>
      arabic ? (labelsAr[ingredient] ?? ingredient) : ingredient;

  static bool _wholeWord(String text, int index, int length) {
    // Arabic prepositions are attached to the word, e.g. "بالمكسرات".
    final beforeOk =
        index == 0 || text[index - 1] == ' ' || text[index - 1] == 'ب';
    final end = index + length;
    final afterOk = end >= text.length || text[end] == ' ';
    return beforeOk && afterOk;
  }
}
