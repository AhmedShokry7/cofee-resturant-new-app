import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/locale/app_locale.dart';

/// A product category.
///
/// The database stores [slug] and a stable id; the label is locale aware.
/// [icon] stays an [IconData] in the UI layer and is not persisted: the column
/// is `icon_key` and the mapping happens in the presentation layer.
class CategoryModel {
  const CategoryModel({
    String? label,
    required this.icon,
    this.id,
    this.slug,
    this.nameAr,
    this.nameEn,
    this.descriptionAr,
    this.descriptionEn,
    this.imageUrl,
    this.iconKey,
    this.parentId,
    this.sortOrder = 0,
    this.createdAt,
  }) : _legacyLabel = label ?? '';

  /// Stable id from `catalog.categories.id`. Null for legacy mock data.
  final String? id;

  /// Stable public identifier. Replaces matching categories by name string,
  /// which is what the old model forced the app to do.
  final String? slug;

  final String? parentId;
  final String? nameAr;
  final String? nameEn;
  final String? descriptionAr;
  final String? descriptionEn;
  final String? imageUrl;

  /// Asset key from `catalog.categories.icon_key`, never an IconData.
  final String? iconKey;

  final int sortOrder;
  final DateTime? createdAt;

  /// Kept as a field so the existing call sites are unchanged.
  final IconData icon;

  /// Holds the single-language label used by the old mock data, so
  /// `label` can stay a getter and still return something sensible before the
  /// bilingual columns are populated.
  final String _legacyLabel;

  bool get isArabic => AppLocale.instance.isArabic;

  String get label {
    final ar = nameAr ?? '';
    final en = nameEn ?? '';
    if (ar.trim().isEmpty && en.trim().isEmpty) return _legacyLabel;
    return pickText((ar: ar, en: en), isArabic: isArabic);
  }

  String get description => pickText((
    ar: descriptionAr ?? '',
    en: descriptionEn ?? '',
  ), isArabic: isArabic);

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final ar = Db.textOrNull(json['name_ar']) ?? '';
    final en = Db.textOrNull(json['name_en']) ?? '';
    return CategoryModel(
      id: Db.textOrNull(json['id']),
      slug: Db.textOrNull(json['slug']),
      parentId: Db.textOrNull(json['parent_id']),
      nameAr: ar.isEmpty ? null : ar,
      nameEn: en.isEmpty ? null : en,
      descriptionAr: Db.textOrNull(json['description_ar']),
      descriptionEn: Db.textOrNull(json['description_en']),
      imageUrl: Db.textOrNull(json['image_url']),
      iconKey: Db.textOrNull(json['icon_key']),
      sortOrder: Db.asInt(json['sort_order']),
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
      // IconData cannot come from the database. The UI resolves iconKey to an
      // asset; until a category declares one, fall back to a neutral glyph so
      // the grid never renders a broken icon.
      icon: resolveCategoryIcon(Db.textOrNull(json['icon_key'])),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'slug': slug,
    'parent_id': parentId,
    'name_ar': nameAr,
    'name_en': nameEn,
    'description_ar': descriptionAr,
    'description_en': descriptionEn,
    'image_url': imageUrl,
    'icon_key': iconKey,
    'sort_order': sortOrder,
    'created_at': createdAt?.toIso8601String(),
  };

  CategoryModel copyWith({
    String? id,
    String? slug,
    String? label,
    IconData? icon,
    String? nameAr,
    String? nameEn,
    String? iconKey,
    DateTime? createdAt,
  }) => CategoryModel(
    id: id ?? this.id,
    slug: slug ?? this.slug,
    nameAr: nameAr ?? this.nameAr,
    nameEn: nameEn ?? this.nameEn,
    iconKey: iconKey ?? this.iconKey,
    icon: icon ?? this.icon,
    sortOrder: sortOrder,
    createdAt: createdAt ?? this.createdAt,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryModel && (other.id ?? other.slug) == (id ?? slug);

  @override
  int get hashCode => Object.hash(id, slug);

  @override
  String toString() => 'CategoryModel($slug, $label)';
}

/// Categories follow the persisted catalog order. For legacy rows that have
/// the same sort order, newer rows come first; ID is the deterministic fallback.
int compareCategoriesByCreatedAt(CategoryModel a, CategoryModel b) {
  final bySortOrder = a.sortOrder.compareTo(b.sortOrder);
  if (bySortOrder != 0) return bySortOrder;

  final aCreatedAt = a.createdAt;
  final bCreatedAt = b.createdAt;
  if (aCreatedAt != null && bCreatedAt != null) {
    final byCreatedAt = bCreatedAt.compareTo(aCreatedAt);
    if (byCreatedAt != 0) return byCreatedAt;
  } else if (aCreatedAt != null) {
    return -1;
  } else if (bCreatedAt != null) {
    return 1;
  }

  final left = a.id;
  final right = b.id;
  final leftNumber = left == null ? null : int.tryParse(left);
  final rightNumber = right == null ? null : int.tryParse(right);
  if (leftNumber != null && rightNumber != null) {
    return leftNumber.compareTo(rightNumber);
  }
  if (leftNumber != null) return -1;
  if (rightNumber != null) return 1;
  return (left ?? '').compareTo(right ?? '');
}

/// Maps a persisted `icon_key` to an icon.
///
/// Unknown keys resolve to a neutral placeholder rather than throwing, so a new
/// category added in the admin panel renders immediately instead of crashing.
IconData resolveCategoryIcon(String? key) {
  switch (key) {
    case 'hot_coffee':
      return AppIcons.coffeeHot;
    case 'cold_coffee':
      return AppIcons.coffeeIced;
    case 'tea':
      return AppIcons.tea;
    case 'desserts':
      return AppIcons.dessert;
    case 'snacks':
      return AppIcons.snack;
    case 'milkshakes':
      return AppIcons.milkshake;
    case 'soft_drinks':
      return AppIcons.softDrink;
    case 'bakery':
      return AppIcons.bakery;
    case 'donuts':
      return AppIcons.donut;
    case 'bundles':
      return AppIcons.bundle;
    default:
      return AppIcons.grid;
  }
}
