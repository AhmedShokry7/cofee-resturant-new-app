import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/features/notifications/data/services/push_service.dart';
import 'package:new_coffee/features/notifications/data/services/push_tap_opener.dart';
import 'package:new_coffee/features/orders/presentation/views/order_details_page.dart';

const _orderId = '4db6e1a4-2f31-4b0a-9d2b-7c1f5e6a8b90';
final _testShellOwner = Object();

RemoteMessage _orderPush() => RemoteMessage(
  data: {'related_entity_type': 'order', 'related_entity_id': _orderId},
);

class _RouteRecorder extends NavigatorObserver {
  String? pushedName;
  Object? pushedArguments;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushedName = route.settings.name;
    pushedArguments = route.settings.arguments;
  }
}

void main() {
  setUp(() {
    PushService.takePendingRoute();
    PushService.deactivateMainShell(_testShellOwner);
  });
  tearDown(() {
    PushService.takePendingRoute();
    PushService.deactivateMainShell(_testShellOwner);
  });

  test('cold-start order push queues its exact route and order ID', () {
    openPushRoute(_orderPush());

    final pending = PushService.takePendingRoute();
    expect(pending?.route, OrderDetailsPage.routeName);
    expect(pending?.arguments, _orderId);
    expect(PushService.takePendingRoute(), isNull);
  });

  testWidgets('a mounted splash navigator still queues until shell readiness', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        home: const Scaffold(body: Text('splash')),
        routes: {
          OrderDetailsPage.routeName: (_) =>
              const Scaffold(body: Text('order details')),
        },
      ),
    );

    openPushRoute(_orderPush());
    await tester.pumpAndSettle();

    expect(find.text('splash'), findsOneWidget);
    expect(find.text('order details'), findsNothing);
    expect(PushService.hasActiveMainShell, isFalse);
    expect(PushService.takePendingRoute()?.arguments, _orderId);
  });

  testWidgets('warm order push navigates with its exact order ID', (
    tester,
  ) async {
    PushService.activateMainShell(_testShellOwner);
    final recorder = _RouteRecorder();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        navigatorObservers: [recorder],
        home: const Scaffold(body: Text('home')),
        routes: {
          OrderDetailsPage.routeName: (_) =>
              const Scaffold(body: Text('order details')),
        },
      ),
    );

    openPushRoute(_orderPush());
    await tester.pumpAndSettle();

    expect(recorder.pushedName, OrderDetailsPage.routeName);
    expect(recorder.pushedArguments, _orderId);
    expect(find.text('order details'), findsOneWidget);
  });

  test('disposing an older shell cannot clear a replacement shell', () {
    final older = Object();
    final replacement = Object();
    PushService.activateMainShell(older);
    PushService.activateMainShell(replacement);

    PushService.deactivateMainShell(older);
    expect(PushService.hasActiveMainShell, isTrue);

    PushService.deactivateMainShell(replacement);
    expect(PushService.hasActiveMainShell, isFalse);
  });
}
