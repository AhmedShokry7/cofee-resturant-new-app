import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_event_request.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_reservation.dart';
import 'package:new_coffee/features/customer_reservations/data/repositories/customer_reservation_repository.dart';
import 'package:new_coffee/features/customer_reservations/presentation/views/my_reservations_page.dart';
import 'package:new_coffee/shared/widgets/page_tabs.dart';

class _Repository extends CustomerReservationRepository {
  int reservationReads = 0;
  int eventReads = 0;
  @override
  Future<List<CustomerReservation>> listMine() async {
    reservationReads++;
    return [];
  }

  @override
  Future<List<CustomerEventRequest>> listMyEventRequests() async {
    eventReads++;
    return [];
  }
}

void main() {
  for (final rtl in [false, true]) {
    testWidgets(
      'reservation tabs switch on tap/swipe without new reads / rtl=$rtl',
      (tester) async {
        AppLocale.instance.debugSet(
          rtl ? AppLanguage.arabic : AppLanguage.english,
        );
        SupabaseService.debugSetSignedIn(true);
        addTearDown(SupabaseService.debugReset);
        final repository = _Repository();
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: MyReservationsPage(repository: repository),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(PageTabs),
            matching: find.text(S.eventRequests),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(S.noEventRequestsYet).hitTestable(), findsOneWidget);
        await tester.drag(find.byType(TabBarView), Offset(rtl ? -600 : 600, 0));
        await tester.pumpAndSettle();
        expect(tester.widget<PageTabs>(find.byType(PageTabs)).selectedIndex, 0);
        expect(
          find.text(S.reservationsEmptyTitle).hitTestable(),
          findsOneWidget,
        );
        expect(repository.reservationReads, 1);
        expect(repository.eventReads, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
