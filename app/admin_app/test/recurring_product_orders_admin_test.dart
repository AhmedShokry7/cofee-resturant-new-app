import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/recurring_product_orders_admin/data/repositories/admin_recurring_product_order_repository.dart';
import 'package:admin_app/features/recurring_product_orders_admin/presentation/pages/recurring_product_orders_page.dart';

import 'golden_harness.dart';

SupabaseClient _fixtureClient({
  required bool withSchedule,
  void Function(Map<String, dynamic>)? onWorkspaceRequest,
}) => SupabaseClient(
  'https://recurring.test',
  'test-key',
  authOptions: const FlutterAuthClientOptions(
    autoRefreshToken: false,
    persistSession: false,
  ),
  httpClient: MockClient((request) async {
    if (request.url.path ==
        '/rest/v1/rpc/admin_customer_product_subscription_branches') {
      return http.Response(
        jsonEncode([
          {
            'id': 'branch-1',
            'name_ar': 'فرع الرياض',
            'name_en': 'Riyadh branch',
          },
        ]),
        200,
        headers: {'content-type': 'application/json'},
        request: request,
      );
    }
    if (request.url.path ==
        '/rest/v1/rpc/admin_list_customer_product_subscription_workspace') {
      onWorkspaceRequest?.call(
        Map<String, dynamic>.from(
          jsonDecode(request.body) as Map<String, dynamic>,
        ),
      );
      return http.Response(
        jsonEncode({
          'items': withSchedule
              ? [
                  {
                    'id': 'schedule-1',
                    'name': 'Office coffee',
                    'status': 'active',
                    'recurrence_type': 'weekly',
                    'interval_value': 1,
                    'branch_id': 'branch-1',
                    'branch_name_ar': 'فرع الرياض',
                    'branch_name_en': 'Riyadh branch',
                    'customer_name': 'Test customer',
                    'customer_phone': '0500000000',
                    'created_at': '2026-12-28T09:00:00Z',
                    'next_run_at': '2027-01-02T06:00:00Z',
                    'fulfillment_type': 'pickup',
                    'estimated_subtotal': 20,
                    'estimated_tax': 3,
                    'estimated_delivery_fee': 0,
                    'pending_count': 1,
                    'items': [
                      {
                        'product_id': 'coffee-1',
                        'product_name_ar': 'قهوة',
                        'product_name_en': 'Coffee',
                        'quantity': 2,
                        'unit_price': 10,
                        'line_estimate': 20,
                        'is_available': true,
                      },
                    ],
                    'runs': [],
                  },
                ]
              : [],
          'total': withSchedule ? 1 : 0,
          'limit': 25,
          'offset': 0,
        }),
        200,
        headers: {'content-type': 'application/json'},
        request: request,
      );
    }
    return http.Response('{}', 404, request: request);
  }),
);

Future<void> _pumpRecurringPage(
  WidgetTester tester, {
  required double width,
  required bool dark,
  required bool arabic,
  required bool withSchedule,
  void Function(Map<String, dynamic>)? onWorkspaceRequest,
}) async {
  tester.view.physicalSize = Size(width, 920);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  AppLocale.instance.debugSet(
    arabic ? AppLanguage.arabic : AppLanguage.english,
  );
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? ThemeClass.dark() : ThemeClass.light(),
      home: Directionality(
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: RecurringProductOrdersPage(
            repository: AdminRecurringProductOrderRepository(
              _fixtureClient(
                withSchedule: withSchedule,
                onWorkspaceRequest: onWorkspaceRequest,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  test('workspace RPC applies server filters and parses a schedule page', () async {
    Map<String, dynamic>? params;
    final client = SupabaseClient(
      'https://recurring.test',
      'test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        persistSession: false,
      ),
      httpClient: MockClient((request) async {
        if (request.url.path !=
            '/rest/v1/rpc/admin_list_customer_product_subscription_workspace') {
          return http.Response('{}', 404, request: request);
        }
        params = Map<String, dynamic>.from(
          jsonDecode(request.body) as Map<String, dynamic>,
        );
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': 'schedule-1',
                'status': 'active',
                'recurrence_type': 'weekly',
                'interval_value': 2,
                'branch_id': 'branch-1',
                'branch_name_en': 'Riyadh branch',
                'customer_name': 'Test customer',
                'created_at': '2026-12-30T09:00:00Z',
                'next_run_at': '2027-01-02T06:00:00Z',
                'estimated_subtotal': 20,
                'estimated_tax': 3,
                'estimated_delivery_fee': 5,
                'estimated_total': 23,
                'items': [
                  {
                    'product_id': 'coffee-1',
                    'product_name_en': 'Coffee',
                    'quantity': 2,
                    'unit_price': 10,
                    'line_estimate': 20,
                  },
                ],
                'runs': [
                  {
                    'id': 'run-1',
                    'scheduled_for': '2026-12-23T06:00:00Z',
                    'status': 'completed',
                    'order_number': '0000421',
                  },
                ],
              },
            ],
            'total': 51,
            'limit': 25,
            'offset': 25,
          }),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );

    final result = await AdminRecurringProductOrderRepository(client).list(
      search: 'Test customer',
      branchId: 'branch-1',
      status: 'awaiting_confirmation',
      limit: 25,
      offset: 25,
    );

    expect(params?['p_search'], 'Test customer');
    expect(params?['p_branch_id'], 'branch-1');
    expect(params?['p_status'], 'awaiting_confirmation');
    expect(params?['p_limit'], 25);
    expect(params?['p_offset'], 25);
    expect(result.total, 51);
    expect(result.offset, 25);
    expect(result.items.single.customerName, 'Test customer');
    expect(result.items.single.items.single.lineEstimate, 20);
    expect(result.items.single.estimatedTotal, 23);
    expect(result.items.single.occurrences.single.orderNumber, '0000421');
  });

  testWidgets('compact empty workspace keeps its filters reachable', (
    tester,
  ) async {
    await _pumpRecurringPage(
      tester,
      width: 360,
      dark: false,
      arabic: false,
      withSchedule: false,
    );

    expect(find.text(S.recurringProductOrders), findsOneWidget);
    expect(find.text(S.recurringNoSchedules), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide RTL dark schedule details render without overflow', (
    tester,
  ) async {
    await _pumpRecurringPage(
      tester,
      width: 1440,
      dark: true,
      arabic: true,
      withSchedule: true,
    );

    expect(find.text('Test customer'), findsOneWidget);
    await tester.tap(find.text('Test customer'));
    await tester.pumpAndSettle();
    expect(find.text('Office coffee'), findsNWidgets(2));
    expect(find.textContaining('قهوة × 2'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'wide schedule page uses the paid-subscription directory layout',
    (tester) async {
      await _pumpRecurringPage(
        tester,
        width: 1440,
        dark: false,
        arabic: true,
        withSchedule: true,
      );

      expect(find.text(S.recurringProductOrders), findsOneWidget);
      expect(find.text(S.recurringMetricSchedules), findsOneWidget);
      expect(find.text(S.recurringMetricActive), findsOneWidget);
      expect(find.text(S.recurringMetricAwaiting), findsOneWidget);
      expect(find.text(S.recurringMetricUnavailableProducts), findsOneWidget);
      expect(find.text(S.recurringMetricsPageScope), findsNWidgets(4));
      expect(find.text(S.recurringProducts), findsOneWidget);
      expect(find.text(S.recurringNextOccurrence), findsOneWidget);
      expect(find.text(S.recurringEstimatedOrderValue), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('status filter still applies to the server workspace query', (
    tester,
  ) async {
    String? requestedStatus;
    await _pumpRecurringPage(
      tester,
      width: 1440,
      dark: false,
      arabic: true,
      withSchedule: true,
      onWorkspaceRequest: (params) {
        requestedStatus = params['p_status']?.toString();
      },
    );

    await tester.tap(find.text(S.status).first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(PopupMenuItem<String?>, S.recurringActive),
    );
    await tester.pumpAndSettle();

    expect(requestedStatus, 'active');
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide LTR dark recurring table stays within its frame', (
    tester,
  ) async {
    await _pumpRecurringPage(
      tester,
      width: 1280,
      dark: true,
      arabic: false,
      withSchedule: true,
    );

    expect(find.text(S.recurringCustomer), findsAtLeastNWidgets(1));
    expect(find.text('Test customer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide RTL recurring directory golden', (tester) async {
    await _pumpRecurringPage(
      tester,
      width: 1440,
      dark: false,
      arabic: true,
      withSchedule: true,
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/recurring_product_orders_wide_ar.png'),
    );
  });

  testWidgets('compact RTL recurring directory golden', (tester) async {
    await _pumpRecurringPage(
      tester,
      width: 360,
      dark: false,
      arabic: true,
      withSchedule: true,
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/recurring_product_orders_compact_ar.png'),
    );
  });

  testWidgets(
    'compact recurring page keeps schedule cards and filters usable',
    (tester) async {
      await _pumpRecurringPage(
        tester,
        width: 360,
        dark: false,
        arabic: true,
        withSchedule: true,
      );

      expect(find.text('Test customer'), findsOneWidget);
      expect(find.text(S.recurringBranch), findsAtLeastNWidgets(1));
      expect(find.text(S.recurringSearchHint), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
