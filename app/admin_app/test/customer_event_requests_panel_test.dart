import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/dining_enums.dart';
import 'package:admin_app/core/models/dining_table.dart';
import 'package:admin_app/features/tables/presentation/widgets/customer_event_requests_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'event requests are visible to floor readers without write actions',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomerEventRequestsPanel(
              requests: [
                {
                  'id': 'event-1',
                  'occasion_type': 'birthday',
                  'status': 'pending',
                  'guest_count': 12,
                  'requested_space_type': 'any',
                  'preferred_start_at': '2026-12-10T15:00:00Z',
                  'customer_name': 'عميل',
                  'customer_phone': '0500000000',
                  'branch_name_ar': 'فرع المعادي',
                  'estimated_budget': 2500,
                  'requested_services': 'زينة وكعكة',
                  'customer_note': 'ترتيب الطاولات قبل الموعد',
                },
              ],
              tables: const [],
              canManage: false,
              onOffer: ({
                required id,
                required amount,
                required List<String> spaceIds,
                required startAt,
                required endAt,
                note,
              }) async => false,
              onReject: (_, _) async => false,
            ),
          ),
        ),
      );

      expect(find.textContaining(S.eventBirthday), findsOneWidget);
      expect(find.text('إرسال عرض'), findsNothing);
      expect(find.text('رفض الطلب'), findsNothing);

      await tester.tap(find.textContaining(S.eventBirthday));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text(S.eventCustomerDetails), findsNWidgets(2));
      expect(find.text(S.eventGuestCount), findsWidgets);
      expect(find.text(S.eventBudget), findsWidgets);
      expect(find.text(S.eventRequestedServices), findsWidgets);
      expect(find.textContaining(S.eventCustomerNote), findsWidgets);
      expect(find.textContaining('ترتيب الطاولات قبل الموعد'), findsWidgets);
    },
  );

  testWidgets('rejecting a request requires and submits a reason', (
    tester,
  ) async {
    String? submittedId;
    String? submittedReason;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerEventRequestsPanel(
            requests: [
              {
                'id': 'event-reject-1',
                'occasion_type': 'birthday',
                'status': 'pending',
                'guest_count': 8,
                'requested_space_type': 'any',
                'customer_name': 'عميل',
              },
            ],
            tables: const [],
            canManage: true,
            onOffer: ({
              required id,
              required amount,
              required List<String> spaceIds,
              required startAt,
              required endAt,
              note,
            }) async => false,
            onReject: (id, reason) async {
              submittedId = id;
              submittedReason = reason;
              return true;
            },
          ),
        ),
      ),
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'رفض الطلب'));
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, S.eventRejectTitle);
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    await tester.enterText(
      find.byType(TextField),
      'المكان غير متاح في الموعد المطلوب',
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(submittedId, 'event-reject-1');
    expect(submittedReason, 'المكان غير متاح في الموعد المطلوب');
    expect(find.text(S.eventRequestRejected), findsOneWidget);
  });

  testWidgets('selected room image is resolved for the details dialog', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerEventRequestsPanel(
            requests: [
              {
                'id': 'event-space-image',
                'occasion_type': 'birthday',
                'status': 'quoted',
                'guest_count': 8,
                'requested_space_type': 'room',
                'quoted_space_id': 'space-1',
                'quoted_space_name': 'الغرفة الخاصة',
                'quoted_space_options': [
                  {'id': 'space-1', 'name': 'الغرفة الخاصة'},
                ],
                'quoted_start_at': '2026-12-10T15:00:00Z',
                'customer_name': 'عميل',
              },
            ],
            tables: const [
              DiningTable(
                id: 'space-1',
                branchId: 'branch-1',
                name: 'الغرفة الخاصة',
                area: DiningArea.privateRoom,
                imageUrl: 'https://example.test/room.jpg',
              ),
            ],
            canManage: false,
            onOffer: ({
              required id,
              required amount,
              required List<String> spaceIds,
              required startAt,
              required endAt,
              note,
            }) async => false,
            onReject: (_, _) async => false,
          ),
        ),
      ),
    );

    await tester.tap(find.text(S.eventBirthday).first);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(2));
  });

  testWidgets('confirmed events display a preparation countdown when close', (
    tester,
  ) async {
    final soon = DateTime.now().add(const Duration(hours: 2));
    final startAt = soon.toUtc().toIso8601String();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerEventRequestsPanel(
            requests: [
              {
                'id': 'event-soon',
                'occasion_type': 'birthday',
                'status': 'confirmed',
                'guest_count': 14,
                'requested_space_type': 'room',
                'quoted_start_at': startAt,
                'quoted_end_at': soon
                    .add(const Duration(hours: 3))
                    .toUtc()
                    .toIso8601String(),
                'customer_name': 'عميل المناسبة',
                'quoted_space_name': 'الغرفة الكبيرة',
              },
            ],
            tables: const [],
            canManage: false,
            onOffer: ({
              required id,
              required amount,
              required List<String> spaceIds,
              required startAt,
              required endAt,
              note,
            }) async => false,
            onReject: (_, _) async => false,
          ),
        ),
      ),
    );

    expect(find.textContaining(S.eventStartsSoon), findsOneWidget);
    expect(find.textContaining('الغرفة الكبيرة'), findsOneWidget);
    expect(find.textContaining('050'), findsNothing);
  });

  testWidgets('an empty queue says so instead of drawing nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerEventRequestsPanel(
            requests: const [],
            tables: const [],
            canManage: true,
            onOffer: ({
              required id,
              required amount,
              required List<String> spaceIds,
              required startAt,
              required endAt,
              note,
            }) async => false,
            onReject: (_, _) async => false,
          ),
        ),
      ),
    );

    expect(find.text(S.eventRequestsEmpty), findsOneWidget);
  });

  testWidgets(
    'wide screens place up to four readable cards side by side at content height',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 1400,
                child: CustomerEventRequestsPanel(
                  requests: [
                    for (var i = 0; i < 6; i++)
                      {
                        'id': 'event-$i',
                        'occasion_type': 'birthday',
                        'status': 'pending',
                        'guest_count': 12,
                        'requested_space_type': 'any',
                        'preferred_start_at': '2026-12-10T15:00:00Z',
                        'customer_name': 'عميل',
                        'customer_phone': '0500000000',
                        'branch_name_ar': 'فرع المعادي',
                      },
                  ],
                  tables: const [],
                  canManage: false,
                  onOffer: ({
                    required id,
                    required amount,
                    required List<String> spaceIds,
                    required startAt,
                    required endAt,
                    note,
                  }) async => false,
                  onReject: (_, _) async => false,
                ),
              ),
            ),
          ),
        ),
      );

      final cards = find.byType(InkWell);
      expect(cards, findsNWidgets(6));
      final first = tester.getRect(cards.at(0));
      final fourth = tester.getRect(cards.at(3));
      expect(first.top, fourth.top, reason: 'first four share one row');
      expect(first.width, closeTo(fourth.width, 0.01));
      expect(tester.getRect(cards.at(4)).top, greaterThan(first.top));
      expect(first.height, lessThan(420), reason: 'card fits its content');
    },
  );
}
