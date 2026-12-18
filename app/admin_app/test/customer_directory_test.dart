import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_metrics.dart';
import 'package:admin_app/features/customers/presentation/models/customer_filter.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_cards.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_directory.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_page_body.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_table.dart';
import 'package:admin_app/shared/widgets/admin_pagination.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';

AdminCustomer _customer(
  int index, {
  bool vip = false,
  bool blacklisted = false,
  int orders = 0,
}) => AdminCustomer(
  id: 'c$index',
  fullName: 'Customer $index',
  email: 'customer$index@example.com',
  ordersCount: orders,
  totalSpent: orders * 10,
  isVip: vip,
  isBlacklisted: blacklisted,
  createdAt: DateTime(2026, 1, index),
  lastOrderAt: orders > 0 ? DateTime(2026, 9, 1) : null,
);

List<AdminCustomer> _customers({int count = 6}) => [
  for (var index = 1; index <= count; index++)
    _customer(index, vip: index == 1, orders: index == 1 ? 2 : 0),
];

Widget _wrap(Widget child, {double width = 1100, double height = 700}) =>
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(width: width, height: height, child: child),
        ),
      ),
    );

void _setViewport(
  WidgetTester tester, {
  double width = 1400,
  double height = 1000,
}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _directory(
  List<AdminCustomer> customers, {
  int? total,
  int page = 0,
  String search = '',
  ValueChanged<String>? onSearchChanged,
  ValueChanged<CustomerFilter>? onFilterChanged,
  ValueChanged<int>? onPageChanged,
  ValueChanged<AdminCustomer>? onOpen,
  ValueChanged<CustomerExportRequest>? onExport,
  ValueListenable<bool>? exporting,
}) => CustomerDirectory(
  customers: customers,
  total: total ?? customers.length,
  page: page,
  search: search,
  filter: CustomerFilter.all,
  onSearchChanged: onSearchChanged ?? (_) {},
  onFilterChanged: onFilterChanged ?? (_) {},
  onPageChanged: onPageChanged ?? (_) {},
  onOpen: onOpen ?? (_) {},
  onExport: onExport ?? (_) {},
  exporting: exporting,
);

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('the directory requests the next server page', (tester) async {
    _setViewport(tester);
    var requestedPage = 0;
    await tester.pumpWidget(
      _wrap(
        _directory(
          _customers(count: 9),
          total: 12,
          onPageChanged: (value) => requestedPage = value,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Customer 1'), findsOneWidget);
    expect(find.text('Customer 9'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AdminPagination),
        matching: find.text('2'),
      ),
    );
    expect(requestedPage, 1);
  });

  testWidgets('the filters narrow the directory', (tester) async {
    _setViewport(tester);
    await tester.pumpWidget(_wrap(_directory(_customers())));
    await tester.pump();

    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VIP customers'));
    await tester.pumpAndSettle();

    expect(find.text('Customer 1'), findsOneWidget);
    expect(find.text('Customer 2'), findsNothing);
    expect(find.text('VIP customers'), findsOneWidget);
  });

  testWidgets('the search field updates the query and requests a bounded page', (tester) async {
    _setViewport(tester);
    var search = '';
    var requestedQuery = '';
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _wrap(
          _directory(
            _customers(),
            search: search,
            onSearchChanged: (value) {
              requestedQuery = value;
              setState(() => search = value);
            },
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Customer 3');
    await tester.pump();

    expect(find.text('Customer 1'), findsNothing);
    expect(find.text('Customer 6'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(CustomerTable),
        matching: find.text('Customer 3'),
      ),
      findsOneWidget,
    );
    expect(requestedQuery, 'Customer 3');
  });

  testWidgets('exporting uses the selected rows, or all filtered rows', (
    tester,
  ) async {
    _setViewport(tester);
    CustomerExportRequest? exported;
    await tester.pumpWidget(
      _wrap(_directory(_customers(), onExport: (rows) => exported = rows)),
    );
    await tester.pump();

    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pump();
    await tester.tap(find.text('Export'));
    await tester.pump();

    expect(exported?.selectedIds, {'c1'});

    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await tester.tap(find.text('Export'));
    await tester.pump();

    expect(exported?.selectedIds, hasLength(6));
  });

  testWidgets('opening a customer uses the real row', (tester) async {
    _setViewport(tester);
    AdminCustomer? opened;
    await tester.pumpWidget(
      _wrap(_directory(_customers(), onOpen: (customer) => opened = customer)),
    );
    await tester.pump();

    await tester.tap(find.text('Customer 2'));
    await tester.pump();

    expect(opened?.id, 'c2');
  });

  testWidgets('narrow screens use the customer cards fallback', (tester) async {
    _setViewport(tester);
    AdminCustomer? opened;
    await tester.pumpWidget(
      _wrap(
        _directory(_customers(), onOpen: (customer) => opened = customer),
        width: 600,
      ),
    );
    await tester.pump();

    expect(find.byType(CustomerCards), findsOneWidget);

    await tester.tap(find.text('Customer 1'));
    await tester.pump();

    expect(opened?.id, 'c1');
  });

  testWidgets('the pagination speaks Arabic numerals', (tester) async {
    _setViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    await tester.pumpWidget(_wrap(_directory(_customers(count: 12))));
    await tester.pump();

    expect(
      find.text(localizeDigits(S.customersRowsLabel(1, 9, 12))),
      findsOneWidget,
    );
  });

  testWidgets('the metric cards show the aggregates from the backend', (
    tester,
  ) async {
    _setViewport(tester, width: 1200, height: 900);
    final exporting = ValueNotifier<bool>(false);
    addTearDown(exporting.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerPageBody(
            customers: _customers(),
            metrics: const AdminCustomerMetrics(
              totalCustomers: 42,
              newCustomers: 7,
              currentBuyers: 2,
              currentSpent: 300,
              currentRepeatBuyers: 1,
            ),
            search: '',
            onSearchChanged: (_) {},
            onOpen: (_) {},
            onExport: (_) {},
            exporting: exporting,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('150.00'), findsOneWidget);
    expect(find.byType(CurrencyIcon), findsWidgets);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(find.byIcon(Icons.trending_up_rounded), findsNothing);
    expect(find.byIcon(Icons.trending_down_rounded), findsNothing);
  });
}
