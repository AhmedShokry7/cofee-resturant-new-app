import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_cards.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_page_body.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_summary_cards.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_summary_metric_format.dart';

AdminOrder _order({String id = 'o1', String orderNumber = '1001'}) =>
    AdminOrder(
      id: id,
      orderNumber: orderNumber,
      customerName: 'Ahmed',
      fulfillmentType: 'delivery',
      status: 'pending',
      paymentStatus: 'paid',
      subtotal: 20,
      discountTotal: 0,
      deliveryFee: 0,
      taxTotal: 0,
      grandTotal: 20,
    );

void _setViewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('orders filters fit a narrow screen without overflow', (
    tester,
  ) async {
    _setViewport(tester, 360);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderPageBody(
            orders: <AdminOrder>[_order()],
            search: '',
            onSearchChanged: (_) {},
            onChangeStatus: (_, _) {},
            onOpen: (_) {},
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('#1001'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet orders scroll as one page through the last card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderPageBody(
            orders: List.generate(
              5,
              (index) => _order(id: 'tablet-$index', orderNumber: '30$index'),
            ),
            search: '',
            onSearchChanged: (_) {},
            onChangeStatus: (_, _) {},
            onOpen: (_) {},
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final downwardScrollables = tester
        .widgetList<Scrollable>(find.byType(Scrollable))
        .where((scrollable) => scrollable.axisDirection == AxisDirection.down)
        .toList();
    expect(
      downwardScrollables.where(
        (scrollable) => scrollable.physics is! NeverScrollableScrollPhysics,
      ),
      hasLength(1),
    );
    expect(
      downwardScrollables.where(
        (scrollable) => scrollable.physics is NeverScrollableScrollPhysics,
      ),
      hasLength(1),
    );

    final finalOrder = find.text('#304');
    await tester.ensureVisible(finalOrder);
    await tester.pumpAndSettle();
    expect(tester.getRect(finalOrder).bottom, lessThanOrEqualTo(820));
    expect(find.byType(OrderSummaryCards), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('orders count follows the panel language', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderPageBody(
            orders: <AdminOrder>[_order()],
            search: '',
            onSearchChanged: (_) {},
            onChangeStatus: (_, _) {},
            onOpen: (_) {},
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(OrderSummaryMetricFormat.digits(S.ordersRowsLabel(1, 1, 1))),
      findsOneWidget,
    );
  });

  testWidgets('page header follows a live language change', (tester) async {
    Widget app() => ListenableBuilder(
      listenable: AppLocale.instance,
      builder: (context, _) => MaterialApp(
        home: Scaffold(
          body: OrderPageBody(
            orders: <AdminOrder>[_order()],
            search: '',
            onSearchChanged: (_) {},
            onChangeStatus: (_, _) {},
            onOpen: (_) {},
            onRefresh: () async {},
          ),
        ),
      ),
    );

    await tester.pumpWidget(app());
    expect(find.text('Orders'), findsOneWidget);
    expect(
      find.text('Review orders, update their status, and track paid revenue.'),
      findsOneWidget,
    );

    AppLocale.instance.debugSet(AppLanguage.arabic);
    await tester.pumpAndSettle();

    expect(find.text('الطلبات'), findsOneWidget);
    expect(find.text('تابع جميع طلبات متجرك من مكان واحد.'), findsOneWidget);
  });

  testWidgets('pull to refresh asks the directory for the rows again', (
    tester,
  ) async {
    _setViewport(tester, 360);
    var refreshes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderPageBody(
            orders: <AdminOrder>[_order()],
            search: '',
            onSearchChanged: (_) {},
            onChangeStatus: (_, _) {},
            onOpen: (_) {},
            onRefresh: () async => refreshes += 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final refresh = tester.widget<RefreshIndicator>(
      find.descendant(
        of: find.byType(OrderPageBody),
        matching: find.byType(RefreshIndicator),
      ),
    );
    await refresh.onRefresh();

    expect(refreshes, 1);
  });

  testWidgets('a manager moves an order straight from its card', (
    tester,
  ) async {
    _setViewport(tester, 360);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderPageBody(
            orders: <AdminOrder>[_order()],
            search: '',
            onSearchChanged: (_) {},
            onChangeStatus: (_, _) {},
            onOpen: (_) {},
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(OrderCard),
        matching: find.byType(PopupMenuButton<String>),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a reader without the write permission gets no status menu', (
    tester,
  ) async {
    _setViewport(tester, 360);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderPageBody(
            orders: <AdminOrder>[_order()],
            search: '',
            onSearchChanged: (_) {},
            onChangeStatus: (_, _) {},
            onOpen: (_) {},
            onRefresh: () async {},
            canManage: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('#1001'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(OrderCard),
        matching: find.byType(PopupMenuButton<String>),
      ),
      findsNothing,
    );
  });
}
