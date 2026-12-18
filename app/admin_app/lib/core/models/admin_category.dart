import 'package:admin_app/core/locale/app_locale.dart';

/// A category the admin can put a product in.
class AdminCategory {
  const AdminCategory({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    this.descriptionAr,
    this.descriptionEn,
    this.isActive = true,
    this.imageUrl,
    this.productCount = 0,
    this.slug = '',
    this.iconKey,
    this.sortOrder = 0,
    this.createdAt,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String? descriptionAr;
  final String? descriptionEn;
  final bool isActive;
  final String? imageUrl;
  final int productCount;

  /// المعرّف المستقر للتصنيف في `catalog.categories.slug`.
  ///
  /// قاعدة توصيات العميل تختار تصنيفات الموسم بهذا لا بالاسم: تغيير اسم تصنيف
  /// لا يكسر القاعدة حينها. اللوحة كانت تقرأ الصف بلا هذا العمود رغم أنه يصل
  /// منها، لأن عرض `to_jsonb(c)` يجلب أعمدة التصنيف كلها.
  final String slug;

  /// `icon_key` كما خزّنته اللوحة، أو null بلا مفتاح. دائرة التصنيف عند
  /// العميل ترسم رمزًا من هذا المفتاح حين لا صورة.
  final String? iconKey;

  /// The persisted category position.
  final int sortOrder;

  /// The creation time used as a fallback for legacy rows with equal ranks.
  final DateTime? createdAt;

  /// The category name in the language of the admin panel.
  ///
  /// A name that was left empty stays empty.
  String nameFor(AppLanguage language) {
    return language.isArabic ? nameAr : nameEn;
  }

  AdminCategory copyWith({
    String? id,
    String? nameAr,
    String? nameEn,
    String? descriptionAr,
    bool clearDescriptionAr = false,
    String? descriptionEn,
    bool clearDescriptionEn = false,
    bool? isActive,
    String? imageUrl,
    bool clearImageUrl = false,
    int? productCount,
    String? slug,
    String? iconKey,
    bool clearIconKey = false,
    int? sortOrder,
    DateTime? createdAt,
  }) {
    return AdminCategory(
      id: id ?? this.id,
      nameAr: nameAr ?? this.nameAr,
      nameEn: nameEn ?? this.nameEn,
      descriptionAr: clearDescriptionAr
          ? null
          : (descriptionAr ?? this.descriptionAr),
      descriptionEn: clearDescriptionEn
          ? null
          : (descriptionEn ?? this.descriptionEn),
      isActive: isActive ?? this.isActive,
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      productCount: productCount ?? this.productCount,
      slug: slug ?? this.slug,
      iconKey: clearIconKey ? null : (iconKey ?? this.iconKey),
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory AdminCategory.fromRow(Map<String, dynamic> row) {
    return AdminCategory(
      id: '${row['id'] ?? ''}',
      nameAr: '${row['name_ar'] ?? ''}',
      nameEn: '${row['name_en'] ?? ''}',
      descriptionAr: row['description_ar'] as String?,
      descriptionEn: row['description_en'] as String?,
      isActive: row['is_active'] != false,
      imageUrl: row['image_url'] as String?,
      productCount: (row['product_count'] as num?)?.toInt() ?? 0,
      slug: '${row['slug'] ?? ''}',
      iconKey: row['icon_key'] as String?,
      sortOrder:
          (row['sort_order'] as num?)?.toInt() ??
          int.tryParse('${row['sort_order'] ?? ''}') ??
          0,
      createdAt: DateTime.tryParse('${row['created_at'] ?? ''}'),
    );
  }
}

/// Keeps the admin list, its Excel export, and the customer catalog aligned.
int compareAdminCategoriesByOrder(AdminCategory a, AdminCategory b) {
  final byOrder = a.sortOrder.compareTo(b.sortOrder);
  if (byOrder != 0) return byOrder;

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

  return a.id.compareTo(b.id);
}
