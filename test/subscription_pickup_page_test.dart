import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_pickup_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_pickup_page.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

class Fixture {
  final writes = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> history = [];
  Completer<dynamic>? writeGate;
  bool loseAck = false;
  bool historyFailure = false;
  Future<dynamic> Function(String branch)? productsOverride;
  int historyCalls = 0;
  late final repo = SubscriptionPickupRepository(
    customerIdProvider: () => 'fixture-owner',
    rpc: call,
  );
  Map<String, dynamic> ticket(String status) => {
    'id': 'request-1',
    'request_number': 'SUB-42',
    'subscription_id': 'subscription-1',
    'branch_id': 'branch-1',
    'branch_name_ar': 'الفرع الأول',
    'branch_name_en': 'First branch',
    'pickup_date': '2026-12-25',
    'status': status,
    'quantity': 3,
    'remaining_cups': status == 'cancelled' ? 3 : 0,
    'cups_reserved': status == 'cancelled' ? 0 : 3,
    'pickup_code': 'ABC12345',
    'created_at': '2026-12-24T12:00:00Z',
    'lines': [
      {
        'product_id': 'product-1',
        'name_ar': 'لاتيه',
        'name_en': 'Latte',
        'quantity': 1,
      },
      {
        'product_id': 'product-2',
        'name_ar': 'قهوة',
        'name_en': 'Coffee',
        'quantity': 2,
      },
    ],
  };
  Future<dynamic> call(String name, Map<String, dynamic> body) async {
    switch (name) {
      case 'subscription_pickup_branches':
        return [
          for (final id in ['branch-1', 'branch-2'])
            {
              'branch_id': id,
              'name_ar': id == 'branch-1' ? 'الفرع الأول' : 'الفرع الثاني',
              'name_en': id == 'branch-1' ? 'First branch' : 'Second branch',
              'pickup_date': '2026-12-25',
              'remaining_cups': history.isEmpty
                  ? 3
                  : history.first['remaining_cups'],
              'cups_reserved': history.isEmpty
                  ? 0
                  : history.first['cups_reserved'],
            },
        ];
      case 'subscription_pickup_products':
        if (productsOverride != null) {
          return productsOverride!(body['p_branch_id'] as String);
        }
        return [
          {'product_id': 'product-1', 'name_ar': 'لاتيه', 'name_en': 'Latte'},
          if (body['p_branch_id'] == 'branch-1')
            {'product_id': 'product-2', 'name_ar': 'قهوة', 'name_en': 'Coffee'},
        ];
      case 'my_subscription_pickup_requests':
        historyCalls++;
        if (historyFailure) throw TimeoutException('history unavailable');
        return history;
      case 'my_subscription_pickup_request':
        return history.firstOrNull;
      case 'place_subscription_pickup_request':
        writes.add(Map.of(body));
        final gate = writeGate;
        if (gate != null) return gate.future;
        history = [ticket('pending')];
        if (loseAck) {
          loseAck = false;
          throw TimeoutException('lost ack');
        }
        return history.single;
      case 'update_subscription_pickup_request':
        history = [ticket('cancelled')];
        return history.single;
    }
    throw StateError('Unexpected RPC $name');
  }
}

final boundary = GlobalKey();
Future<void> pump(
  WidgetTester tester,
  Fixture fixture, {
  double width = 390,
  bool arabic = false,
  bool dark = false,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  AppLocale.instance.debugSet(
    arabic ? AppLanguage.arabic : AppLanguage.english,
  );
  SupabaseService.debugSetSignedIn(true);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? ThemeClass.dark() : ThemeClass.light(),
      builder: (_, child) => MediaQuery(
        data: MediaQueryData(
          size: Size(width, 1000),
          textScaler: TextScaler.linear(scale),
        ),
        child: Directionality(
          textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
          child: child!,
        ),
      ),
      home: RepaintBoundary(
        key: boundary,
        child: SubscriptionPickupPage(
          subscription: const CustomerSubscription(
            id: 'subscription-1',
            planId: 'plan-1',
            planNameAr: 'باقة القهوة',
            planNameEn: 'Coffee plan',
            cupsEntitled: 3,
          ),
          repository: fixture.repo,
          liveUpdates: false,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> add(WidgetTester tester, String product, int count) async {
  final button = find.byKey(ValueKey('pickup-add:$product'));
  await tester.ensureVisible(button);
  for (var i = 0; i < count; i++) {
    await tester.tap(button);
    await tester.pump();
  }
}

Future<void> send(WidgetTester tester) async {
  final button = find.text(S.pickupRequestSend);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('PICKUP_CAPTURE')) return;
  await tester.runAsync(() async {
    final image =
        await (boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('.tmp/subreq24-$name.png')
        .writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('IBM Plex Sans Arabic');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonts.addFont(
        rootBundle.load('assets/fonts/IBMPlexSansArabic-$weight.ttf'),
      );
    }
    await fonts.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(SupabaseService.debugReset);
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
  testWidgets(
    'selects three included products, server date, no payment, one submission',
    (tester) async {
      final f = Fixture();
      await pump(tester, f);
      await capture(tester, 'customer-form-en-light');
      await add(tester, 'product-1', 1);
      await add(tester, 'product-2', 2);
      expect(find.text(S.pickupRequestSelection(3, 0)), findsOneWidget);
      final gate = Completer<dynamic>();
      f.writeGate = gate;
      final button = find.text(S.pickupRequestSend);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      await tester.tap(find.text(S.adding), warnIfMissed: false);
      await tester.pump();
      expect(f.writes, hasLength(1));
      expect(f.writes.single['p_lines'], [
        {'product_id': 'product-1', 'quantity': 1},
        {'product_id': 'product-2', 'quantity': 2},
      ]);
      expect(f.writes.single['p_pickup_date'], '2026-12-25');
      gate.complete(f.ticket('pending'));
      await tester.pumpAndSettle();
      expect(find.text('SUB-42'), findsWidgets);
      expect(find.text('ABC12345'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'unknown ack locks edits, recovers same request without another write',
    (tester) async {
      final f = Fixture()..loseAck = true;
      await pump(tester, f);
      await add(tester, 'product-1', 1);
      await send(tester);
      expect(find.text(S.pickupRequestUnknown), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      final retry = find.text(S.retry);
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(find.text(S.pickupRequestUnknown), findsNothing);
      expect(find.text('SUB-42'), findsWidgets);
      expect(f.writes, hasLength(1));
    },
  );
  testWidgets(
    'customer cancellation returns reserved balance and closes request',
    (tester) async {
      final f = Fixture();
      await pump(tester, f);
      await add(tester, 'product-1', 1);
      await send(tester);
      final cancel = find.text(S.cancel);
      await tester.ensureVisible(cancel);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.confirm));
      await tester.pumpAndSettle();
      expect(find.text(S.pickupRequestBalance(3, 0)), findsOneWidget);
      expect(find.text(S.pickupRequestCancelled), findsWidgets);
      expect(await f.repo.pending('subscription-1'), isNull);
    },
  );
  testWidgets(
    'branch switch keeps eligible quantity and removes excluded selection',
    (tester) async {
      final f = Fixture();
      await pump(tester, f);
      await add(tester, 'product-1', 1);
      await add(tester, 'product-2', 1);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second branch').last);
      await tester.pumpAndSettle();
      expect(find.text('Coffee'), findsNothing);
      expect(find.text(S.pickupRequestSelection(1, 2)), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('First branch').last);
      await tester.pumpAndSettle();
      expect(find.text(S.pickupRequestSelection(1, 2)), findsOneWidget);
      expect(f.writes, isEmpty);
    },
  );
  testWidgets('late branch response cannot restore products from old branch', (
    tester,
  ) async {
    final f = Fixture();
    await pump(tester, f);
    final gate = Completer<dynamic>();
    f.productsOverride = (branch) async => branch == 'branch-2'
        ? gate.future
        : [
            {'product_id': 'product-1', 'name_ar': 'لاتيه', 'name_en': 'Latte'},
          ];
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second branch').last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('First branch').last);
    await tester.pumpAndSettle();
    gate.complete([
      {
        'product_id': 'old-product',
        'name_ar': 'قديم',
        'name_en': 'Old branch only',
      },
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Latte'), findsOneWidget);
    expect(find.text('Old branch only'), findsNothing);
  });
  testWidgets('history failure leaves current products and submission usable', (
    tester,
  ) async {
    final f = Fixture()..historyFailure = true;
    await pump(tester, f);
    await add(tester, 'product-1', 1);
    final submit = find.text(S.pickupRequestSend);
    await tester.ensureVisible(submit);
    expect(find.textContaining(S.pickupRequestError), findsOneWidget);
    expect(
      tester
          .widget<CustomFilledButton>(
            find.ancestor(
              of: submit,
              matching: find.byType(CustomFilledButton),
            ),
          )
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });
  for (final config in [
    (320.0, true, true, 1.5),
    (1100.0, false, false, 1.0),
  ]) {
    testWidgets('ready ticket responsive RTL/theme ${config.$1}', (
      tester,
    ) async {
      final f = Fixture()..history = [Fixture().ticket('ready')];
      await pump(
        tester,
        f,
        width: config.$1,
        arabic: config.$2,
        dark: config.$3,
        scale: config.$4,
      );
      await tester.drag(find.byType(ListView), const Offset(0, 1000));
      await tester.pumpAndSettle();
      // The pickup secret is no longer shown on this page: the only numbers
      // a customer relays are the ones under Show QR code.
      expect(find.text('ABC12345'), findsNothing);
      expect(find.text(S.cancel), findsNothing);
      expect(tester.takeException(), isNull);
      await capture(
        tester,
        'customer-ready-${config.$2 ? 'ar-dark' : 'en-light'}',
      );
    });
  }
}
