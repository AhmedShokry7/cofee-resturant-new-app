import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:toastification/toastification.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/views/product_subscription_form_page.dart';

void main() {
  tearDown(() {
    SupabaseService.debugSetClient(null);
    SupabaseService.debugSetSignedIn(false);
  });

  testWidgets('customer creates a recurring schedule through the form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(440, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AppLocale.instance.debugSet(AppLanguage.english);
    Map<String, dynamic>? createdPayload;
    final client = SupabaseClient(
      'https://subscriptions.test',
      'test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        persistSession: false,
      ),
      httpClient: MockClient((request) async {
        if (request.url.path == '/rest/v1/branches') {
          return http.Response(
            jsonEncode([
              {'id': 'branch-test', 'name_en': 'Test branch'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path ==
            '/rest/v1/rpc/customer_recurring_product_catalog') {
          return http.Response(
            jsonEncode([
              {
                'id': 'product-test',
                'name_en': 'Test coffee',
                'unit_price': 12.5,
                'currency_code': 'SAR',
                'is_available': true,
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path == '/rest/v1/rpc/quote_customer_product_order') {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'product_id': 'product-test',
                  'quantity': 1,
                  'unit_price': 12.5,
                  'line_total': 12.5,
                },
              ],
              'subtotal': 12.5,
              'tax_total': 1.875,
              'delivery_fee': 0,
              'grand_total': 14.375,
              'currency_code': 'SAR',
              'is_estimate': true,
            }),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path == '/rest/v1/customer_addresses') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path ==
            '/rest/v1/rpc/create_customer_product_subscription') {
          createdPayload =
              (jsonDecode(request.body) as Map<String, dynamic>)['p_payload']
                  as Map<String, dynamic>;
          return http.Response(
            '"subscription-test"',
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        return http.Response('{}', 404, request: request);
      }),
    );
    SupabaseService.debugSetClient(client);
    SupabaseService.debugSetSignedIn(true);

    await tester.pumpWidget(
      ToastificationWrapper(
        child: const MaterialApp(home: ProductSubscriptionFormPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Test coffee'), findsOneWidget);
    await tester.tap(find.textContaining('Test coffee').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(S.recurringEstimatedTotal),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text(S.recurringEstimatedTotal), findsOneWidget);
    await tester.tap(find.text(S.createSubscription));
    await tester.pumpAndSettle();

    expect(createdPayload, isNotNull);
    expect(createdPayload!['branch_id'], 'branch-test');
    expect(createdPayload!['recurrence_type'], 'weekly');
    expect(createdPayload!['fulfillment_type'], 'pickup');
    expect(createdPayload!['items'], [
      {'product_id': 'product-test', 'quantity': 1},
    ]);
    expect(createdPayload!['idempotency_key'], isNotEmpty);
    expect(find.text(S.createSubscription), findsNothing);
  });
}
