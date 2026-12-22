import 'package:new_coffee/core/feedback/app_toastification.dart';

import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/navigation/app_route_observer.dart';
import 'package:new_coffee/core/navigation/notification_routes.dart';
import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/features/checkout/presentation/views/payment_success_page.dart';
import 'package:new_coffee/features/notifications/data/services/push_service.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// The banners shown for a push that arrives while the app is open.
///
/// The system drawer is silent in that case, so the message is read from the
/// data of the push in the language the customer uses, and it can be opened
/// from the banner the same way a banner of a closed app is.
///
/// The banner lives on the messenger of the root navigator: a push can arrive
/// on any screen, and the customer must be able to read it without whatever
/// screen they are on being replaced.
class ForegroundPushBanners {
  StreamSubscription<RemoteMessage>? _subscription;

  /// Starts showing the banners. Safe to call once, from the app root.
  void start() {
    _subscription ??= PushService.onForegroundMessage.listen(_show);
  }

  /// Stops the banners, so a message cannot reach a messenger that is gone.
  void stop() {
    _subscription?.cancel();
    _subscription = null;
  }

  void _show(RemoteMessage message) {
    final isOrderStatus =
        message.data['related_entity_type'] == 'order' ||
        message.data['type'] == 'order_status';
    if (isOrderStatus &&
        AppRouteObserver.instance.currentRouteName.value ==
            PaymentSuccessPage.routeName) {
      // The freshly created order is already being confirmed on this page.
      // Keep its push from covering the in-page success celebration.
      return;
    }

    final arabic = AppLocale.instance.isArabic;
    final title =
        message.data[arabic ? 'title_ar' : 'title_en'] ??
        message.notification?.title ??
        '';
    final body =
        message.data[arabic ? 'body_ar' : 'body_en'] ??
        message.notification?.body ??
        '';
    final messenger = rootScaffoldMessengerKey.currentState;
    if (messenger == null || (title.isEmpty && body.isEmpty)) return;

    final open = openForNotification(
      relatedEntityType: message.data['related_entity_type'],
      type: message.data['type'],
      destination: message.data['destination'],
      relatedEntityId: message.data['related_entity_id'],
    );
    final imageUrl =
        message.notification?.apple?.imageUrl ??
        message.notification?.android?.imageUrl ??
        message.data['image_url'];
    messenger
      ..dismissAppToasts()
      ..showAppToast(
        SnackBar(
          persist: false,
          content: Row(
            children: [
              Expanded(
                child: Text(
                  [title, body].where((part) => part.isNotEmpty).join(' — '),
                ),
              ),
              if (imageUrl != null && imageUrl.trim().isNotEmpty) ...[
                SizedBox(width: AppSpacing.sm),
                SizedBox(
                  width: AppSizes.px48,
                  height: AppSizes.px48,
                  child: DbImage(
                    image: imageUrl,
                    borderRadius: BorderRadius.circular(AppRadius.r8),
                  ),
                ),
              ],
            ],
          ),
          action: open == null
              ? null
              : SnackBarAction(
                  label: S.open,
                  onPressed: () => rootNavigatorKey.currentState?.pushNamed(
                    open.route,
                    arguments: open.arguments,
                  ),
                ),
        ),
      );
  }
}
