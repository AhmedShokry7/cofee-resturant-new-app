import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

/// Durable Home data contains presentation metadata only. In particular, its
/// codecs have no fields for money, discounts, availability, stock or allergens.
class HomeCatalogueSnapshot {
  const HomeCatalogueSnapshot({
    required this.banners,
    required this.categories,
    required this.products,
    required this.bundles,
  });

  final List<BannerModel> banners;
  final List<CategoryModel> categories;
  final List<HomeProductPresentation> products;
  final List<HomeBundlePresentation> bundles;

  Map<String, Object?> toJson() => {
    'banners': [for (final value in banners) value.toJson()],
    'categories': [for (final value in categories) value.toJson()],
    'products': [for (final value in products) value.toJson()],
    'bundles': [for (final value in bundles) value.toJson()],
  };

  factory HomeCatalogueSnapshot.fromJson(Object? value) {
    final json = Map<String, dynamic>.from(value! as Map);
    return HomeCatalogueSnapshot(
      banners: [
        for (final item in (json['banners'] as List? ?? const []))
          BannerModel.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
      categories: [
        for (final item in (json['categories'] as List? ?? const []))
          CategoryModel.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
      products: [
        for (final item in (json['products'] as List? ?? const []))
          HomeProductPresentation.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
      ],
      bundles: [
        for (final item in (json['bundles'] as List? ?? const []))
          HomeBundlePresentation.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
      ],
    );
  }
}

/// Fields needed to paint a product card, without its commercial record.
class HomeProductPresentation {
  const HomeProductPresentation({
    required this.id,
    required this.image,
    this.fallbackName,
    this.fallbackDescription,
    this.fallbackCategory,
    this.primaryImageUrl,
    this.nameAr,
    this.nameEn,
    this.descriptionAr,
    this.descriptionEn,
    this.categoryAr,
    this.categoryEn,
    this.imageUrls = const [],
    this.imageFit = 'cover',
    this.imageAlignment = 'center',
  });

  final String id;
  final String image;
  final String? fallbackName;
  final String? fallbackDescription;
  final String? fallbackCategory;
  final String? primaryImageUrl;
  final String? nameAr;
  final String? nameEn;
  final String? descriptionAr;
  final String? descriptionEn;
  final String? categoryAr;
  final String? categoryEn;
  final List<String> imageUrls;
  final String imageFit;
  final String imageAlignment;

  factory HomeProductPresentation.fromProduct(ProductModel product) =>
      HomeProductPresentation(
        id: product.id,
        image: product.image,
        fallbackName: product.name,
        fallbackDescription: product.description,
        fallbackCategory: product.category,
        primaryImageUrl: product.primaryImageUrl,
        nameAr: product.nameAr,
        nameEn: product.nameEn,
        descriptionAr: product.descriptionAr,
        descriptionEn: product.descriptionEn,
        categoryAr: product.categoryAr,
        categoryEn: product.categoryEn,
        imageUrls: product.imageUrls,
        imageFit: product.imageFit,
        imageAlignment: product.imageAlignment,
      );

  factory HomeProductPresentation.fromJson(Map<String, dynamic> json) =>
      HomeProductPresentation(
        id: json['id'] as String,
        image: json['image'] as String? ?? '',
        fallbackName: json['fallback_name'] as String?,
        fallbackDescription: json['fallback_description'] as String?,
        fallbackCategory: json['fallback_category'] as String?,
        primaryImageUrl: json['primary_image_url'] as String?,
        nameAr: json['name_ar'] as String?,
        nameEn: json['name_en'] as String?,
        descriptionAr: json['description_ar'] as String?,
        descriptionEn: json['description_en'] as String?,
        categoryAr: json['category_ar'] as String?,
        categoryEn: json['category_en'] as String?,
        imageUrls: (json['image_urls'] as List? ?? const []).cast<String>(),
        imageFit: json['image_fit'] as String? ?? 'cover',
        imageAlignment: json['image_alignment'] as String? ?? 'center',
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'image': image,
    'fallback_name': fallbackName,
    'fallback_description': fallbackDescription,
    'fallback_category': fallbackCategory,
    'primary_image_url': primaryImageUrl,
    'name_ar': nameAr,
    'name_en': nameEn,
    'description_ar': descriptionAr,
    'description_en': descriptionEn,
    'category_ar': categoryAr,
    'category_en': categoryEn,
    'image_urls': imageUrls,
    'image_fit': imageFit,
    'image_alignment': imageAlignment,
  };

  /// The production card requires a ProductModel. This adapter creates a
  /// clearly unverified view model; `NaN` is an explicit unavailable sentinel,
  /// never a zero/free price. `pricePending` blocks its commercial surface.
  ProductModel toCardModel() => ProductModel(
    id: id,
    name: fallbackName,
    description: fallbackDescription,
    category: fallbackCategory,
    image: image,
    primaryImageUrl: primaryImageUrl,
    nameAr: nameAr,
    nameEn: nameEn,
    descriptionAr: descriptionAr,
    descriptionEn: descriptionEn,
    categoryAr: categoryAr,
    categoryEn: categoryEn,
    imageUrls: imageUrls,
    imageFit: imageFit,
    imageAlignment: imageAlignment,
    price: double.nan,
    presentationOnly: true,
  );
}

/// Bundle card metadata plus component labels/images. Component pricing and
/// availability are deliberately excluded.
class HomeBundlePresentation {
  const HomeBundlePresentation({
    required this.id,
    this.fallbackTitle,
    this.fallbackSubtitle,
    this.nameAr,
    this.nameEn,
    this.descriptionAr,
    this.descriptionEn,
    this.imageUrl,
    this.components = const [],
    this.sortOrder = 0,
  });

  final String id;
  final String? fallbackTitle;
  final String? fallbackSubtitle;
  final String? nameAr;
  final String? nameEn;
  final String? descriptionAr;
  final String? descriptionEn;
  final String? imageUrl;
  final List<BundleComponent> components;
  final int sortOrder;

  factory HomeBundlePresentation.fromBundle(BundleModel bundle) =>
      HomeBundlePresentation(
        id: bundle.id,
        fallbackTitle: bundle.title,
        fallbackSubtitle: bundle.subtitle,
        nameAr: bundle.nameAr,
        nameEn: bundle.nameEn,
        descriptionAr: bundle.descriptionAr,
        descriptionEn: bundle.descriptionEn,
        imageUrl: bundle.imageUrl,
        components: bundle.components,
        sortOrder: bundle.sortOrder,
      );

  factory HomeBundlePresentation.fromJson(Map<String, dynamic> json) =>
      HomeBundlePresentation(
        id: json['id'] as String,
        fallbackTitle: json['fallback_title'] as String?,
        fallbackSubtitle: json['fallback_subtitle'] as String?,
        nameAr: json['name_ar'] as String?,
        nameEn: json['name_en'] as String?,
        descriptionAr: json['description_ar'] as String?,
        descriptionEn: json['description_en'] as String?,
        imageUrl: json['image_url'] as String?,
        components: [
          for (final value in (json['components'] as List? ?? const []))
            BundleComponent.fromJson(Map<String, dynamic>.from(value as Map)),
        ],
        sortOrder: json['sort_order'] as int? ?? 0,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'fallback_title': fallbackTitle,
    'fallback_subtitle': fallbackSubtitle,
    'name_ar': nameAr,
    'name_en': nameEn,
    'description_ar': descriptionAr,
    'description_en': descriptionEn,
    'image_url': imageUrl,
    'sort_order': sortOrder,
    'components': [for (final component in components) component.toJson()],
  };

  BundleModel toCardModel() => BundleModel(
    id: id,
    title: fallbackTitle,
    subtitle: fallbackSubtitle,
    nameAr: nameAr,
    nameEn: nameEn,
    descriptionAr: descriptionAr,
    descriptionEn: descriptionEn,
    imageUrl: imageUrl,
    isActive: true,
    sortOrder: sortOrder,
    components: components,
    productIds: components.map((component) => component.productId).toList(),
    price: double.nan,
    presentationOnly: true,
  );
}
