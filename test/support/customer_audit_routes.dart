import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/features/assistant/presentation/views/assistant_page.dart';
import 'package:new_coffee/features/addresses/presentation/views/address_form_page.dart';
import 'package:new_coffee/features/addresses/data/model/address_model.dart';
import 'package:new_coffee/features/addresses/presentation/views/address_form_route_args.dart';
import 'package:new_coffee/features/checkout/presentation/views/add_address_page.dart';
import 'package:new_coffee/features/auth/presentation/views/otp_page.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/bundles/presentation/views/bundle_details_page.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/presentation/views/banner_details_page.dart';
import 'package:new_coffee/features/home/presentation/views/see_all_products_page.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/presentation/views/leave_review_page.dart';
import 'package:new_coffee/features/orders/presentation/views/order_details_page.dart';
import 'package:new_coffee/features/orders/presentation/views/track_order_page.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plan_details_page.dart';

import 'no_network_tile_provider.dart';

// Synthetic route fixtures shared by the visual audit and offline profile probe.
List<({String route, Object arguments})> customerAuditArgumentRoutes() {
  const product = ProductModel(
    id: 'audit-product',
    name: 'Audit Coffee',
    nameAr: 'قهوة اختبار',
    nameEn: 'Audit Coffee',
    category: 'Coffee',
    description: 'Local visual audit product.',
    price: 18,
    image: AppImages.product,
  );
  const bundle = BundleModel(
    id: 'audit-bundle',
    title: 'Audit bundle',
    subtitle: 'Local visual audit bundle.',
    productIds: ['audit-product'],
    price: 18,
    nameAr: 'باقة اختبار',
    nameEn: 'Audit bundle',
    descriptionAr: 'باقة محلية لمراجعة الشاشة.',
    descriptionEn: 'Local visual audit bundle.',
    components: [BundleComponent(productId: 'audit-product', quantity: 1)],
  );
  const plan = SubscriptionPlan(
    id: 'audit-plan',
    code: 'AUDIT',
    nameAr: 'خطة اختبار',
    nameEn: 'Audit plan',
    descriptionAr: 'خطة محلية لمراجعة الشاشة.',
    descriptionEn: 'Local visual audit plan.',
    price: 25,
    cupsPerCycle: 3,
  );
  const activeOrder = OrderItemModel(
    id: 'audit-order-line',
    orderId: 'audit-order',
    orderNumber: 'ORD-AUDIT-001',
    product: product,
    status: OrderStatus.active,
    quantity: 1,
    unitPrice: 18,
    lineTotal: 18,
    fulfillmentType: 'pickup',
    databaseStatus: 'preparing',
    grandTotal: 18,
  );
  const completedOrder = OrderItemModel(
    id: 'audit-completed-line',
    orderId: 'audit-completed-order',
    orderNumber: 'ORD-AUDIT-002',
    product: product,
    status: OrderStatus.completed,
    quantity: 1,
    unitPrice: 18,
    lineTotal: 18,
    fulfillmentType: 'pickup',
    databaseStatus: 'completed',
    grandTotal: 18,
  );
  const banner = BannerModel(
    id: 'audit-banner',
    image: AppImages.product,
    titleAr: 'عرض اختبار',
    titleEn: 'Audit offer',
    subtitleAr: 'شريط محلي لاختبار الوجهة.',
    subtitleEn: 'Local banner route fixture.',
    descriptionAr: 'هذه بيانات محلية لمراجعة شاشة تفاصيل العرض.',
    descriptionEn: 'Local fixture for the banner details screen.',
    ctaLabelAr: 'عرض المنتجات',
    ctaLabelEn: 'View products',
    target: BannerTarget.none,
    isPublished: true,
  );
  const address = AddressModel(
    id: 'audit-address',
    label: 'Home',
    details: 'Riyadh',
    latitude: 24.7136,
    longitude: 46.6753,
  );

  return [
    (
      route: AddressFormPage.routeName,
      arguments: AddressFormRouteArgs(
        address: address,
        tileProvider: NoNetworkTileProvider(),
      ),
    ),
    (
      route: AddAddressPage.routeName,
      arguments: AddressFormRouteArgs(
        address: address,
        tileProvider: NoNetworkTileProvider(),
      ),
    ),
    (
      route: AssistantPage.routeName,
      arguments: const AssistantPageArgs(isReturning: true, firstName: 'Ahmed'),
    ),
    (route: ProductDetailsPage.routeName, arguments: product),
    (route: BundleDetailsPage.routeName, arguments: bundle),
    (
      route: SubscriptionPlanDetailsPage.routeName,
      arguments: SubscriptionPlanDetailsArgs(
        plan: plan,
        branchId: 'audit-branch',
      ),
    ),
    (route: OrderDetailsPage.routeName, arguments: activeOrder),
    (route: BannerDetailsPage.routeName, arguments: banner),
    (
      route: SeeAllProductsPage.routeName,
      arguments: const SeeAllProductsArgs(
        title: 'Audit products',
        subtitle: 'Fixture based route capture.',
        products: [product],
      ),
    ),
    (route: OtpPage.routeName, arguments: '+966500000000'),
    (route: TrackOrderPage.routeName, arguments: activeOrder),
    (route: LeaveReviewPage.routeName, arguments: completedOrder),
  ];
}
