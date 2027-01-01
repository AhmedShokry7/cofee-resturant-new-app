import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification_delivery.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_campaign_summary_dialog.dart';

void main() {
  testWidgets('campaign details show the reason for an individual skip', (
    tester,
  ) async {
    var requestedOffset = -1;
    final campaign = AdminNotification(
      id: 'campaign:campaign-1',
      type: AdminNotificationType.promo,
      customer: const AdminNotificationCustomer(id: ''),
      push: const AdminNotificationPush(
        state: AdminNotificationPushState.skipped,
        total: 1,
        skipped: 1,
        lastError: 'no_device_token',
      ),
      titleEn: 'A campaign',
      bodyEn: 'Details',
      campaign: const AdminNotificationCampaign(
        id: 'campaign-1',
        isSummary: true,
        recipientCount: 1,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showNotificationCampaignSummaryDialog(
                context: context,
                notification: campaign,
                loadDeliveries: ({search, required offset}) async {
                  requestedOffset = offset;
                  return const AdminNotificationDeliveryPage(
                    total: 1,
                    rows: [
                      AdminNotificationDelivery(
                        notificationId: 'n1',
                        customer: AdminNotificationCustomer(
                          id: 'u1',
                          fullName: 'Mona',
                          email: 'mona@example.test',
                        ),
                        push: AdminNotificationPush(
                          state: AdminNotificationPushState.skipped,
                          total: 1,
                          skipped: 1,
                          lastError: 'no_device_token',
                        ),
                      ),
                    ],
                  );
                },
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final details = find.text(S.notificationsCampaignDeliveryDetails);
    await tester.ensureVisible(details);
    await tester.tap(details);
    await tester.pumpAndSettle();

    expect(requestedOffset, 0);
    expect(find.text('Mona'), findsOneWidget);
    expect(find.text(S.notificationsReasonNoDevice), findsNWidgets(2));
  });
}
