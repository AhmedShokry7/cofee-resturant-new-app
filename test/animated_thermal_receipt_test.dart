import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/addresses/data/repositories/address_repository.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/checkout/data/model/order_model.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:new_coffee/features/checkout/data/repositories/delivery_zone_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/e_receipt_page.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/animated_thermal_receipt.dart';
import 'package:new_coffee/features/coupon/data/repositories/coupon_repository.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';

class _NoOp implements CouponRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _NoOpAddresses implements AddressRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _NoOpPaymentMethods implements PaymentMethodRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _NoOpZones implements DeliveryZoneRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeOrders implements OrdersRepository, OrderInvoiceRepository {
  _FakeOrders(this.invoice);

  final OrderInvoice? invoice;

  @override
  Future<OrderInvoice?> invoiceForOrder(
    String orderId, {
    String intent = 'view',
    String artifact = 'pdfa3_xml',
  }) async => invoice;

  @override
  Future<OrderInvoiceAdjustment?> invoiceAdjustmentDocument(
    OrderInvoiceAdjustment adjustment, {
    String intent = 'view',
    String artifact = 'pdfa3_xml',
  }) async => adjustment;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _SeededCheckoutCubit extends CheckoutCubit {
  _SeededCheckoutCubit(OrderInvoice? invoice)
    : super(
        coupons: _NoOp(),
        addresses: _NoOpAddresses(),
        paymentMethods: _NoOpPaymentMethods(),
        deliveryZoneRepository: _NoOpZones(),
        orders: _FakeOrders(invoice),
        currentUserIdProvider: () => 'receipt-test-user',
        deferInitialLoad: true,
      );

  void seed(OrderModel order) {
    emit(
      state.copyWith(
        lastOrder: order,
        selectedPaymentMethod: const PaymentMethodModel(
          id: 'cash',
          label: 'Cash',
          labelAr: 'نقداً',
          labelEn: 'Cash on delivery',
          code: 'cash',
        ),
      ),
    );
  }
}

final _date = DateTime(2026, 12, 29, 14, 5);

OrderModel _order() => OrderModel(
  id: 'ORD-2026-000123',
  orderId: 'order-123',
  date: _date,
  items: [
    CartItem(
      product: ProductModel(
        id: 'p1',
        nameAr: 'قهوة مختصة إثيوبية',
        nameEn: 'Ethiopian Specialty Coffee',
        price: 18,
        image: '',
        categorySlug: 'hot-coffee',
      ),
      quantity: 2,
    ),
    CartItem(
      product: ProductModel(
        id: 'p2',
        nameAr: 'كيكة التمر',
        nameEn: 'Date Cake',
        price: 14,
        image: '',
        categorySlug: 'dessert',
      ),
    ),
  ],
  // Subtotal row 55 (50 + 5 product discount) − 5 + 10 delivery = 60.
  total: 60,
  fulfillmentType: 'delivery',
  deliveryFee: 10,
  deliveryZoneName: 'حي الروضة',
  deliveryAddress: 'شارع الأمير سلطان، مبنى ١٢',
  productDiscount: 5,
  pointsEarned: 12,
);

OrderInvoice _issuedInvoice() => OrderInvoice(
  invoiceId: 'inv-42',
  invoiceNumber: 'INV-2026-00000042',
  invoiceType: 'simplified',
  status: 'issued',
  currencyCode: 'SAR',
  issuedAt: DateTime(2026, 12, 29, 14, 6),
  documentStatus: 'ready',
  documentUrl: 'https://example.com/invoice.pdf',
  snapshot: const {
    'taxable_amount': 52.17,
    'vat_amount': 7.83,
    'tax_rate': 15,
    'tax_included': true,
    'qr_code': 'INV-2026-00000042|60.00|2026-12-29',
  },
);

void main() {
  setUpAll(() async {
    final font = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await font.load();
    final icons = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await icons.load();
  });

  Widget host(
    Widget home, {
    bool arabic = true,
    ThemeData? theme,
    bool disableAnimations = false,
  }) => MaterialApp(
    theme: theme ?? ThemeClass.light(),
    locale: Locale(arabic ? 'ar' : 'en'),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(disableAnimations: disableAnimations),
      child: child!,
    ),
    home: Directionality(
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(body: ListView(children: [home])),
    ),
  );

  Future<void> openReceipt(
    WidgetTester tester,
    ThemeData theme,
    String locale,
  ) async {
    final cubit = _SeededCheckoutCubit(_issuedInvoice())..seed(_order());
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        locale: Locale(locale),
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const EReceiptPage(),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open-receipt'),
              onPressed: () =>
                  Navigator.of(context)
                      .pushNamed(EReceiptPage.routeName, arguments: true),
              child: const Text('open'),
            ),
          ),
        ),
        builder: (context, child) => MultiBlocProvider(
          providers: [
            BlocProvider<CheckoutCubit>.value(value: cubit),
            RepositoryProvider<OrdersRepository>.value(
              value: _FakeOrders(_issuedInvoice()),
            ),
          ],
          child: Directionality(
            textDirection: locale == 'ar'
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    final buildError = tester.takeException();
    if (buildError != null) throw buildError;
    await tester.tap(find.byKey(const ValueKey('open-receipt')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('receipt finishes printing and shows the whole strip', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      host(const AnimatedThermalReceipt(key: ValueKey('r'), child: _Paper())),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('paper-bottom')), findsOneWidget);
    final bottom = tester.getRect(find.byKey(const ValueKey('paper-bottom')));
    final top = tester.getRect(find.byKey(const ValueKey('paper-top')));
    expect(bottom.bottom, greaterThan(top.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rebuild after printing does not replay the feed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget tree() =>
        host(const AnimatedThermalReceipt(key: ValueKey('r'), child: _Paper()));

    await tester.pumpWidget(tree());
    await tester.pumpAndSettle();
    final settled = tester.getRect(find.byKey(const ValueKey('paper-bottom')));

    await tester.pumpWidget(tree());
    await tester.pump(const Duration(milliseconds: 400));
    final afterRebuild = tester.getRect(
      find.byKey(const ValueKey('paper-bottom')),
    );

    expect(afterRebuild, settled);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion shows the finished strip immediately', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      host(
        const AnimatedThermalReceipt(key: ValueKey('r'), child: _Paper()),
        disableAnimations: true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final bottom = tester.getRect(find.byKey(const ValueKey('paper-bottom')));
    // The strip's end is already at its final place, far below the slot,
    // instead of being mid-feed near the printer.
    expect(bottom.bottom, greaterThan(200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden frames of the real e-receipt screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openReceipt(tester, ThemeClass.light(), 'ar');
    await expectLater(
      find.byType(EReceiptPage),
      matchesGoldenFile('goldens/e_receipt/frame_1_early.png'),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(EReceiptPage),
      matchesGoldenFile('goldens/e_receipt/frame_2_mid.png'),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(EReceiptPage),
      matchesGoldenFile('goldens/e_receipt/completed_ar_light.png'),
    );
    expect(find.text(S.eReceipt), findsWidgets);
    expect(find.text(S.goToMain), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden completed receipt in dark english', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openReceipt(tester, ThemeClass.dark(), 'en');
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(EReceiptPage),
      matchesGoldenFile('goldens/e_receipt/completed_en_dark.png'),
    );
    expect(tester.takeException(), isNull);
  });
}

class _Paper extends StatelessWidget {
  const _Paper();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('TOP OF PAPER', key: ValueKey('paper-top')),
        SizedBox(height: 120),
        Text('BOTTOM OF PAPER', key: ValueKey('paper-bottom')),
      ],
    ),
  );
}
