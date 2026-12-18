import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import 'package:new_coffee/core/navigation/notification_routes.dart';
import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/features/notifications/data/services/push_service.dart';
import 'package:new_coffee/features/notifications/presentation/views/notifications_page.dart';
import 'package:new_coffee/features/marketing/data/marketing_event_recorder.dart';

/// Opens the page behind the notification the customer tapped.
///
/// A tap that opens the app from a cold start can arrive after the root
/// navigator mounts but before the customer shell is active. Its destination
/// waits in [PushService] until the main shell takes it. A tap while the shell
/// is active opens the screen right away.
///
/// The destination comes from [openForNotification], the same function the list
/// uses, so a push and the matching row in the list cannot open two different
/// pages - and neither can lose the order the message is about. A notification
/// that owns no page - a system message - still has to lead somewhere, so the
/// tap opens the notifications list.
void openPushRoute(RemoteMessage message) {
  unawaited(
    const SupabaseMarketingEventRecorder().record(
      eventType: 'notification_opened',
      properties: {
        if (message.messageId != null && message.messageId!.length <= 128)
          'message_id': message.messageId,
        if (message.data['type'] is String)
          'notification_type': message.data['type'],
        if (message.data['related_entity_type'] is String)
          'related_entity_type': message.data['related_entity_type'],
      },
    ),
  );
  final open =
      openForNotification(
        relatedEntityType: message.data['related_entity_type'],
        type: message.data['type'],
        destination: message.data['destination'],
        relatedEntityId: message.data['related_entity_id'],
      ) ??
      const NotificationOpen(route: NotificationsPage.routeName);
  final navigator = rootNavigatorKey.currentState;
  if (navigator != null && PushService.hasActiveMainShell) {
    navigator.pushNamed(open.route, arguments: open.arguments);
    return;
  }
  PushService.setPendingRoute(open);
}
