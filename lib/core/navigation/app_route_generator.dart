import 'package:new_coffee/features/design/presentation/design_screen_theme.dart';
import 'package:new_coffee/core/preview/preview_page_routes.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/navigation/customer_page_route.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/navigation/app_routes.dart';
import 'package:new_coffee/features/auth/presentation/views/email_otp_page.dart';
import 'package:new_coffee/features/auth/presentation/views/otp_page.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/bundles/presentation/views/bundle_details_page.dart';
import 'package:new_coffee/features/assistant/presentation/views/assistant_page.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/presentation/views/banner_details_page.dart';
import 'package:new_coffee/features/home/presentation/views/see_all_products_page.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';
import 'package:new_coffee/features/orders/data/model/order_group.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/presentation/views/leave_review_page.dart';
import 'package:new_coffee/features/orders/presentation/views/order_details_by_id_page.dart';
import 'package:new_coffee/features/orders/presentation/views/order_details_page.dart';
import 'package:new_coffee/features/orders/presentation/views/track_order_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plan_details_page.dart';

/// Routes that require arguments passed via [RouteSettings.arguments].
///
/// A page name that arrives with the wrong argument falls through and the
/// navigator reports the route as unhandled — pushing a route is the caller's
/// contract, not something a screen can be built around here.
class AppRouteGenerator {
  const AppRouteGenerator._();
  static Widget _scoped(String? route, Widget child) {
    if (route == null || route == previewPageRoutes['home']) return child;
    final id = route == ProductDetailsPage.routeName
        ? 'product_details'
        : previewPageRoutes.entries
              .where((e) => e.value == route)
              .firstOrNull
              ?.key;
    return id == null ? child : DesignScreenTheme(pageId: id, child: child);
  }

  static Route<dynamic>? onGenerateRoute(
    RouteSettings settings, {
    Duration transitionDuration = MotionTokens.routeTransition,
  }) {
    final arguments = settings.arguments;
    final Widget? page = switch (settings.name) {
      // The assistant page opens a conversation from what Home already knew
      // about the customer, so its route name alone is not enough to build it.
      AssistantPage.routeName when arguments is AssistantPageArgs =>
        AssistantPage(
          isReturning: arguments.isReturning,
          firstName: arguments.firstName,
        ),
      ProductDetailsPage.routeName when arguments is ProductModel =>
        ProductDetailsPage(product: arguments),
      ProductDetailsPage.routeName when arguments is ProductDetailsArgs =>
        ProductDetailsPage(
          product: arguments.product,
          heroTag: arguments.heroTag,
        ),
      BundleDetailsPage.routeName when arguments is BundleModel =>
        BundleDetailsPage(bundle: arguments),
      // A subscription plan is sold by its row, so the page is built from the
      // plan the caller already has rather than re-reading the plan list.
      SubscriptionPlanDetailsPage.routeName
          when arguments is SubscriptionPlanDetailsArgs =>
        SubscriptionPlanDetailsPage(
          plan: arguments.plan,
          branchId: arguments.branchId,
        ),
      OrderDetailsPage.routeName when arguments is OrderItemModel =>
        OrderDetailsPage(order: arguments),
      OrderDetailsPage.routeName when arguments is OrderGroup =>
        OrderDetailsPage(order: arguments.header, lines: arguments.lines),
      // A notification names an order by id and carries no rows of its own, so
      // the id is read into the frozen invoice before the details are drawn.
      OrderDetailsPage.routeName when arguments is String =>
        OrderDetailsByIdPage(orderId: arguments),
      BannerDetailsPage.routeName when arguments is BannerModel =>
        BannerDetailsPage(banner: arguments),
      SeeAllProductsPage.routeName when arguments is SeeAllProductsArgs =>
        SeeAllProductsPage(args: arguments),
      OtpPage.routeName when arguments is String => OtpPage(phone: arguments),
      OtpPage.routeName when arguments is OtpPageArgs => OtpPage(
        phone: arguments.phone,
        isPhoneChange: arguments.isPhoneChange,
      ),
      EmailOtpPage.routeName when arguments is String => EmailOtpPage(
        email: arguments,
      ),
      EmailOtpPage.routeName when arguments is EmailOtpPageArgs => EmailOtpPage(
        email: arguments.email,
        isSignupConfirmation: arguments.isSignupConfirmation,
      ),
      TrackOrderPage.routeName when arguments is OrderItemModel =>
        TrackOrderPage(order: arguments),
      LeaveReviewPage.routeName when arguments is OrderItemModel =>
        LeaveReviewPage(order: arguments),
      _ => null,
    };
    if (page != null) {
      return CustomerPageRoute<dynamic>(
        settings: settings,
        duration: transitionDuration,
        builder: (context) => _scoped(settings.name, page),
      );
    }

    final staticBuilder = AppRoutes.routes[settings.name];
    if (staticBuilder == null) return null;
    return CustomerPageRoute<dynamic>(
      settings: settings,
      duration: transitionDuration,
      builder: (context) =>
          _scoped(settings.name, Builder(builder: staticBuilder)),
    );
  }
}
