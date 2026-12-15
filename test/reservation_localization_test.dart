import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_event_request.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_reservation.dart';
import 'package:new_coffee/features/customer_reservations/presentation/views/my_reservations_page.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_preorder_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

bool _hasArabic(String text) => text.runes.any((r) => r >= 0x600 && r <= 0x6FF);

void main() {
  tearDown(() {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    SupabaseService.debugSetClient(null);
    SupabaseService.debugSetSignedIn(false);
  });

  test('reservation branch names follow the app language', () {
    final reservation = CustomerReservation.fromJson({
      'id': 'r1',
      'branch_id': 'b1',
      'branch_name_ar': 'فرع المعادي',
      'branch_name_en': 'Maadi Branch',
      'status': 'pending',
      'source': 'customer',
      'reserved_for': '2026-12-20T18:00:00Z',
    });
    final event = CustomerEventRequest.fromJson({
      'id': 'e1',
      'occasion_type': 'birthday',
      'occasion_date': '2026-12-20',
      'preferred_start_at': '2026-12-20T18:00:00Z',
      'preferred_end_at': '2026-12-20T21:00:00Z',
      'guest_count': 10,
      'requested_space_type': 'room',
      'status': 'pending',
      'branch_name_ar': 'فرع المعادي',
      'branch_name_en': 'Maadi Branch',
    });
    final preorder = SubscriptionPreorderRecord.fromDatabase({
      'order_id': 'o1',
      'order_number': '100',
      'branch_name_ar': 'فرع المعادي',
      'branch_name_en': 'Maadi Branch',
      'scheduled_pickup_at': '2026-12-20T18:00:00Z',
      'order_status': 'pending',
      'consumption_status': 'reserved',
    });

    AppLocale.instance.debugSet(AppLanguage.english);
    expect(reservation.branchName, 'Maadi Branch');
    expect(event.branchName, 'Maadi Branch');
    expect(preorder.branchName, 'Maadi Branch');

    AppLocale.instance.debugSet(AppLanguage.arabic);
    expect(reservation.branchName, 'فرع المعادي');
    expect(event.branchName, 'فرع المعادي');
    expect(preorder.branchName, 'فرع المعادي');
  });

  test('reservation strings are single-language in each mode', () {
    final getters = <String Function()>[
      () => S.eventRequests,
      () => S.noEventRequestsYet,
      () => S.noEventRequestsHint,
      () => S.requestEventAction,
      () => S.privateEvent,
      () => S.eventAwaitingBranchReview,
      () => S.eventQuoteAwaitingReply,
      () => S.reservationUnderReview,
      () => S.reservationStatusLabel,
      () => S.reservationPlace,
      () => S.reservationDateTime,
      () => S.yourNotes,
      () => S.branchNote,
      () => S.cancellationReason,
      () => S.requestDate,
      () => S.reservationNumber,
      () => S.chooseSuitableSpace,
      () => S.branchOfferLabel,
      () => S.reservationsEmptyTitle,
      () => S.reservationsEmptyHint,
      () => S.viewDetails,
      () => S.allReservationsInOnePlace,
      () => S.trackBookingsHint,
      () => S.reservationsWord,
      () => S.spaceNameFallback,
      () => S.quoteExpiredContactBranch,
      () => S.spaceNoLongerAvailable,
      () => S.spaceCapacityChangedMsg,
      () => S.quoteResponseFailed,
      () => S.noSpacesForPartySize,
      () => S.eventReminderUpcoming,
      () => S.newBadge,
      () => S.onlinePaymentsBuildDisabled,
      () => S.reservationSpaceCapacity('4'),
      () => S.capacityShort('4'),
      () => S.reservationServicesText('x'),
      () => S.offerValidUntil('x'),
      () => S.viewAllSpaces(3),
      () => S.eventReminderWithName('x'),
      () => S.reservationDetailsTitle('x'),
    ];

    AppLocale.instance.debugSet(AppLanguage.english);
    for (final get in getters) {
      expect(_hasArabic(get()), isFalse, reason: get().toString());
    }

    AppLocale.instance.debugSet(AppLanguage.arabic);
    for (final get in getters) {
      expect(_hasArabic(get()), isTrue, reason: get().toString());
    }
  });

  testWidgets('my reservations page shows no Arabic in English mode', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    final client = SupabaseClient(
      'https://customer-flow.test',
      'publishable-test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        persistSession: false,
      ),
      httpClient: MockClient((request) async {
        return http.Response(
          jsonEncode([]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
          request: request,
        );
      }),
    );
    SupabaseService.debugSetClient(client);
    SupabaseService.debugSetSignedIn(true);

    await tester.pumpWidget(
      MaterialApp(theme: ThemeClass.light(), home: const MyReservationsPage()),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.text('My Reservations'), findsWidgets);
    expect(find.text('Event requests'), findsOneWidget);

    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    expect(texts, isNotEmpty);
    for (final text in texts) {
      expect(
        _hasArabic(text),
        isFalse,
        reason: 'Arabic text in English UI: $text',
      );
    }
  });
}
