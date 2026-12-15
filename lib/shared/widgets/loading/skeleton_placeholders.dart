import 'package:skeletonizer/skeletonizer.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/coupon/data/model/coupon_model.dart';
import 'package:new_coffee/features/loyalty/data/model/reward_model.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/notifications/data/model/notification_model.dart';
import 'package:new_coffee/features/orders/data/model/order_group.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';

/// Deterministic, presentation-only rows that give Skeletonizer a real
/// widget tree to shape.
///
/// These objects never leave the presentation layer. Their ids are namespaced
/// with a sentinel that no repository, cache, cart, favourite, analytics or
/// checkout flow recognises as a real record, every image is empty (so no
/// network request or asset decode is triggered), and every callback attached
/// to a widget built from them is a no-op. Skeletonizer replaces the text and
/// numbers with bones before they can be perceived as content.
class SkeletonPlaceholders {
  const SkeletonPlaceholders._();

  static const String sentinel = '__skeleton_placeholder__';

  static String id(String kind, [int index = 0]) =>
      '${sentinel}_${kind}_$index';

  /// A short, realistic-length word set so text bones match real copy.
  static String words(int count) => BoneMock.words(count);

  static ProductModel product({int index = 0, bool cartLine = false}) {
    return ProductModel(
      id: id('product', index),
      // Image stays empty: DbImage renders its neutral unavailable surface
      // and never builds a NetworkImage from a placeholder.
      image: '',
      name: words(2),
      category: words(1),
      description: BoneMock.paragraph,
      nameAr: words(2),
      nameEn: words(2),
      categoryAr: words(1),
      categoryEn: words(1),
      descriptionAr: BoneMock.paragraph,
      descriptionEn: BoneMock.paragraph,
      // Presentation-only figure; Skeletonizer paints it as a bone, so it is
      // never shown as a price, nor used for a financial calculation.
      price: 24 + (index % 7).toDouble(),
      averageRating: 0,
      reviewCount: 0,
      allergens: const [],
    );
  }

  static List<ProductModel> products(int count) =>
      List.generate(count, (index) => product(index: index));

  static BundleModel bundle({int index = 0}) => BundleModel(
    id: id('bundle', index),
    title: words(2),
    subtitle: BoneMock.subtitle,
    productIds: const [],
    // The bundle price is a layout-only number and is skeletonized before
    // paint; it never reaches pricing, cart or payment code.
    price: 42 + (index % 5).toDouble(),
    imageUrl: null,
  );

  static List<BundleModel> bundles(int count) =>
      List.generate(count, (index) => bundle(index: index));

  static CategoryModel category({int index = 0}) => CategoryModel(
    id: id('category', index),
    slug: id('category', index),
    label: words(1),
    icon: AppIcons.coffee,
    imageUrl: null,
  );

  static List<CategoryModel> categories(int count) =>
      List.generate(count, (index) => category(index: index));

  static BannerModel banner({int index = 0}) => BannerModel(
    id: id('banner', index),
    // Empty image: the real BannerImage/DbImage shows its neutral surface and
    // never creates a NetworkImage for a placeholder.
    image: '',
    titleAr: words(2),
    titleEn: words(2),
  );

  static NotificationModel notification({int index = 0}) => NotificationModel(
    id: id('notification', index),
    title: words(2),
    body: BoneMock.subtitle,
    time: BoneMock.time,
    icon: AppIcons.notification,
    isRead: true,
    imageUrl: null,
    destination: null,
    relatedEntityId: null,
  );

  static List<NotificationModel> notifications(int count) =>
      List.generate(count, (index) => notification(index: index));

  static CouponModel coupon({int index = 0}) => CouponModel(
    id: id('coupon', index),
    // Not a usable code: it cannot be copied into a checkout flow.
    code: id('coupon', index),
    title: words(2),
    description: BoneMock.subtitle,
    discountValue: 0,
  );

  static List<CouponModel> coupons(int count) =>
      List.generate(count, (index) => coupon(index: index));

  static RewardModel reward({int index = 0}) => RewardModel(
    type: RewardTargetType.product,
    targetId: id('reward', index),
    pointsCost: 0,
    id: id('reward', index),
    nameAr: words(2),
    nameEn: words(2),
    imageUrl: null,
  );

  static List<RewardModel> rewards(int count) =>
      List.generate(count, (index) => reward(index: index));

  static OrderGroup order({int index = 0}) {
    final line = OrderItemModel(
      id: id('orderLine', index),
      orderId: id('order', index),
      orderNumber: id('orderNumber', index),
      product: product(index: index),
      status: OrderStatus.active,
      quantity: 1,
      placedAt: DateTime(2024),
      fulfillmentType: 'pickup',
      databaseStatus: 'pending',
      unitPrice: 24,
      lineTotal: 24,
      subtotal: 24,
      grandTotal: 24,
    );
    return OrderGroup(header: line, lines: [line]);
  }

  static List<OrderGroup> orders(int count) =>
      List.generate(count, (index) => order(index: index));

  /// True when a row came from the placeholder factory. Business callbacks
  /// can use this as a final guard in addition to pointer/focus suppression.
  static bool isPlaceholderId(String? value) =>
      value != null && value.startsWith(sentinel);
}
