import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/locale/app_copy.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  ProductModel fullProduct() => ProductModel(
    id: 'p1',
    price: 20,
    oldPrice: 25,
    image: 'https://img.test/p1.png',
    nameAr: 'لاتيه',
    nameEn: 'Latte',
    categoryAr: 'قهوة ساخنة',
    categoryEn: 'Hot Coffee',
    categoryId: 'c1',
    categorySlug: 'hot-coffee',
    slug: 'latte',
    sku: 'CF-001',
    descriptionAr: 'وصف',
    descriptionEn: 'Description',
    isFeatured: true,
    prepMinutes: 4,
    calories: 120,
    discountPercentage: 10,
    discountStartsAt: DateTime.utc(2026, 1, 1),
    discountEndsAt: DateTime.utc(2026, 2, 1),
    appliedDiscountPercentage: 10,
    imageUrls: const <String>[
      'https://img.test/a,with-comma.png',
      'https://img.test/b.png',
    ],
    isPrimaryImageAvailable: true,
    primaryImageUrl: 'https://img.test/b.png',
    imageFit: 'contain',
    imageAlignment: 'bottomRight',
    relatedProductIds: const <String>['p2', 'p3'],
    averageRating: 4.5,
    reviewCount: 12,
    allergens: const <String>['milk', 'nuts'],
    isCatalogActive: true,
    isAvailableAtBranch: false,
    branchUnavailableReason: 'temporarily paused',
  );

  group('snapshot round trip', () {
    test('restores every field, including allergens and ratings', () {
      final original = fullProduct();
      final restored = ProductModel.fromSnapshot(original.toSnapshot());

      expect(restored.id, original.id);
      expect(restored.nameAr, original.nameAr);
      expect(restored.nameEn, original.nameEn);
      expect(restored.categoryAr, original.categoryAr);
      expect(restored.categoryEn, original.categoryEn);
      expect(restored.categoryId, original.categoryId);
      expect(restored.categorySlug, original.categorySlug);
      expect(restored.slug, original.slug);
      expect(restored.sku, original.sku);
      expect(restored.descriptionAr, original.descriptionAr);
      expect(restored.descriptionEn, original.descriptionEn);
      expect(restored.price, original.price);
      expect(restored.oldPrice, original.oldPrice);
      expect(restored.image, original.image);
      expect(restored.isFeatured, original.isFeatured);
      expect(restored.prepMinutes, original.prepMinutes);
      expect(restored.calories, original.calories);
      expect(restored.discountPercentage, original.discountPercentage);
      expect(restored.discountStartsAt, original.discountStartsAt);
      expect(restored.discountEndsAt, original.discountEndsAt);
      expect(
        restored.appliedDiscountPercentage,
        original.appliedDiscountPercentage,
      );
      expect(restored.imageUrls, original.imageUrls);
      expect(
        restored.isPrimaryImageAvailable,
        original.isPrimaryImageAvailable,
      );
      expect(restored.primaryImageUrl, original.primaryImageUrl);
      expect(restored.imageFit, original.imageFit);
      expect(restored.imageAlignment, original.imageAlignment);
      expect(restored.relatedProductIds, original.relatedProductIds);
      expect(restored.averageRating, original.averageRating);
      expect(restored.reviewCount, original.reviewCount);
      expect(restored.allergens, original.allergens);
      expect(restored.isCatalogActive, original.isCatalogActive);
      expect(restored.isAvailableAtBranch, original.isAvailableAtBranch);
      expect(
        restored.branchUnavailableReason,
        original.branchUnavailableReason,
      );
    });

    test('keeps image urls that contain commas intact', () {
      final restored = ProductModel.fromSnapshot(fullProduct().toSnapshot());
      expect(restored.imageUrls.first, 'https://img.test/a,with-comma.png');
    });

    test('keeps an absent allergen list absent, not invented', () {
      const bare = ProductModel(id: 'p2', price: 10, image: '');
      final restored = ProductModel.fromSnapshot(bare.toSnapshot());
      expect(restored.allergens, isEmpty);
      expect(restored.prepMinutes, isNull);
      expect(restored.discountStartsAt, isNull);
    });

    test('carries the fallback copy token of a product without a pair', () {
      const token = ProductModel(
        id: 'p3',
        price: 5,
        image: '',
        nameCopy: AppCopy.bundleLabel,
      );
      final restored = ProductModel.fromSnapshot(token.toSnapshot());
      expect(restored.nameCopy, AppCopy.bundleLabel);
    });
  });

  group('snapshot validation', () {
    test('rejects a snapshot written by a different schema version', () {
      final map = fullProduct().toSnapshot()
        ..['schema'] = ProductModel.snapshotSchemaVersion + 1;
      expect(() => ProductModel.fromSnapshot(map), throwsFormatException);
    });

    test('rejects a snapshot without an id', () {
      final map = fullProduct().toSnapshot()..remove('id');
      expect(() => ProductModel.fromSnapshot(map), throwsFormatException);
    });

    test('rejects a snapshot whose price is not a number', () {
      final map = fullProduct().toSnapshot()..['price'] = 'abc';
      expect(() => ProductModel.fromSnapshot(map), throwsFormatException);
    });
  });

  group('catalogue and branch availability', () {
    test('reads inactive and archived product state from database rows', () {
      final inactive = ProductModel.fromJson({
        'id': 'inactive',
        'base_price': 10,
        'is_active': false,
      });
      final archived = ProductModel.fromJson({
        'id': 'archived',
        'base_price': 10,
        'is_active': true,
        'archived_at': '2026-12-01T00:00:00Z',
      });
      final archivedWithoutActiveField = ProductModel.fromJson({
        'id': 'archived-without-active',
        'base_price': 10,
        'archived_at': '2026-12-01T00:00:00Z',
      });

      expect(inactive.isCatalogActive, isFalse);
      expect(archived.isCatalogActive, isFalse);
      expect(archivedWithoutActiveField.isCatalogActive, isFalse);
    });

    test('copying branch state preserves the availability reason', () {
      final copied = fullProduct().copyWith(price: 18);

      expect(copied.isAvailableAtBranch, isFalse);
      expect(copied.branchUnavailableReason, 'temporarily paused');
    });
  });

  group('copyWith keeps the fields it used to drop', () {
    test('allergens survive a copy that changes something else', () {
      final copied = fullProduct().copyWith(price: 15);
      expect(copied.allergens, <String>['milk', 'nuts']);
    });

    test('ratings survive a copy that changes something else', () {
      final copied = fullProduct().copyWith(price: 15);
      expect(copied.averageRating, 4.5);
      expect(copied.reviewCount, 12);
    });

    test('nameCopy survives a copy that changes something else', () {
      const token = ProductModel(
        id: 'p3',
        price: 5,
        image: '',
        nameCopy: AppCopy.bundleLabel,
      );
      expect(token.copyWith(price: 6).nameCopy, AppCopy.bundleLabel);
    });

    test('allergens can still be replaced', () {
      final copied = fullProduct().copyWith(allergens: const <String>['soy']);
      expect(copied.allergens, <String>['soy']);
    });
  });
}
