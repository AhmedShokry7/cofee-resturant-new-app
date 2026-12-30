import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/locale/app_copy.dart';
import 'package:new_coffee/core/navigation/app_route_observer.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/cart/data/repositories/local_cart_repository.dart';
import 'package:new_coffee/features/cart/data/repositories/cart_repository.dart';
import 'package:new_coffee/features/cart/data/model/cart_line.dart';
import 'package:new_coffee/features/cart/data/model/cart_snapshot.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/branch/data/model/branch_model.dart';
import 'package:new_coffee/features/branch/data/repositories/branch_repository.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/addresses/data/model/address_model.dart';
import 'package:new_coffee/features/checkout/data/model/delivery_zone_model.dart';
import 'package:new_coffee/features/addresses/data/repositories/address_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/delivery_zone_repository.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/pickup_schedule_repository.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/checkout_page.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/checkout_bottom_bar.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/checkout_page_body.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/payment_method_page_body.dart';
import 'package:new_coffee/features/payment/presentation/manager/saved_cards/saved_cards_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/features/coupon/data/model/coupon_model.dart';
import 'package:new_coffee/features/coupon/data/repositories/coupon_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/mock_product_repository.dart';

import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';

class _FakeAddresses implements AddressRepository {
  @override
  Future<List<AddressModel>> listAddresses() async => const [];
  @override
  Future<AddressModel> addAddress({
    required String label,
    required String details,
    double? latitude,
    double? longitude,
    bool isDefault = false,
  }) => throw UnimplementedError();
  @override
  Future<AddressModel> updateAddress({
    required String id,
    required String label,
    required String details,
    double? latitude,
    double? longitude,
  }) => throw UnimplementedError();
  @override
  Future<void> setDefaultAddress(String id) async {}
  @override
  Future<void> removeAddress(String id) async {}
}

class _FakePaymentMethods implements PaymentMethodRepository {
  @override
  Future<List<PaymentMethodModel>> activeMethods() async => const [];
}

class _CheckoutBranches implements BranchRepository {
  @override
  Future<List<Branch>> activeBranches() async => const [
    Branch(id: 'branch-a', code: 'A', nameAr: 'أبو سبيلة', nameEn: 'Abo Sbela'),
    Branch(id: 'branch-b', code: 'B', nameAr: 'بطحان', nameEn: 'Bathan'),
  ];
}

class _FakeDeliveryZones implements DeliveryZoneRepository {
  @override
  Future<List<DeliveryZone>> zonesForBranch(String branchId) async => const [];
  @override
  Future<List<DeliveryZone>> zonesForPoint({
    required String branchId,
    required double latitude,
    required double longitude,
  }) async => const [];
}

class _FakeCoupons implements CouponRepository {
  @override
  Future<List<CouponModel>> activeCoupons() async => const [];
  @override
  Future<Map<String, CouponUsage>> usageForCustomer() async => const {};
  @override
  Future<Map<String, CouponScope>> scopeForCoupons(
    List<CouponModel> coupons,
  ) async => const {};
  @override
  Future<List<CouponLineDiscount>> lineBreakdown({
    required String code,
    required String branchId,
    required double subtotal,
    required List<PlaceOrderLine> lines,
  }) async => const [];
  @override
  Future<ValidatedCoupon> validate({
    required String code,
    required double subtotal,
    String? branchId,
  }) => throw UnimplementedError();
  @override
  Future<ValidatedCoupon> validateForCart({
    required String code,
    required double subtotal,
    required String branchId,
    required List<PlaceOrderLine> lines,
    required int? expectedCartRevision,
  }) => throw UnimplementedError();
}

class _FakeOrders implements OrdersRepository {
  @override
  Future<List<OrderItemModel>> listOrders({
    OrderStatus? status,
    int limit = 100,
  }) async => const [];

  @override
  Future<PlacedOrder> placeOrder({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String idempotencyKey,
    String fulfillmentType = 'pickup',
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    String? note,
  }) => throw UnimplementedError();
  @override
  Future<void> cancelOrder(String orderId, {String? reason}) async {}
  @override
  Future<List<OrderStatusEvent>> orderHistory(String orderId) async => const [];
}

class _FailingCartRepository implements CartRepository {
  int reads = 0;

  @override
  Future<CartSnapshot?> fetchSnapshot({required String branchId}) async {
    reads++;
    throw StateError('isolated server snapshot failure');
  }

  @override
  Future<CartSnapshot> replaceSnapshot({
    required String branchId,
    required int expectedRevision,
    required String operationId,
    required List<CartLine> lines,
  }) => throw UnimplementedError();
}

class _ReentryCheckoutCubit extends CheckoutCubit {
  _ReentryCheckoutCubit()
    : super(
        coupons: _FakeCoupons(),
        addresses: _FakeAddresses(),
        paymentMethods: _FakePaymentMethods(),
        deliveryZoneRepository: _FakeDeliveryZones(),
        orders: _FakeOrders(),
        branchId: 'branch-fixture',
        deferInitialLoad: true,
      );

  final quoteRetries = <bool>[];

  void retainQuoteFailure({AppCopy? reason}) => emit(
    state.copyWith(
      quoteError: 'failed',
      quoteLoading: false,
      quoteErrorReason: reason,
    ),
  );

  @override
  Future<void> ensureLoaded() async {}

  @override
  Future<void> refreshCheckoutQuote(
    List<CartItem> items, {
    bool forceRetry = false,
  }) async {
    if (state.quoteError != null && !forceRetry) return;
    if (!forceRetry && state.quoteLoading) return;
    quoteRetries.add(forceRetry);
    emit(state.copyWith(quoteLoading: false, quoteError: 'failed'));
  }
}

void main() {
  setUpAll(() async {
    final brandFont = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await brandFont.load();
    final iconFont = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await iconFont.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SupabaseService.debugReset();
    AppLocale.instance.debugSet(AppLanguage.english);
  });

  testWidgets('a valid empty schedule has no Retry or selectable future day', (
    tester,
  ) async {
    final branches = BranchCubit(repository: _CheckoutBranches());
    final cart = CartCubit(
      cartRepository: LocalCartRepository(),
      catalogRepository: const MockProductRepository(),
    );
    final checkout = CheckoutCubit(
      coupons: _FakeCoupons(),
      addresses: _FakeAddresses(),
      paymentMethods: _FakePaymentMethods(),
      deliveryZoneRepository: _FakeDeliveryZones(),
      orders: _FakeOrders(),
      branchId: 'branch-a',
      deferInitialLoad: true,
      pickupClock: () => DateTime.utc(2026, 12, 24, 8),
      pickupScheduleRepository: PickupScheduleRepository(
        rpc: (name, params) async => {
          'service_date': '2026-12-24',
          'day_starts_at': '2026-12-23T21:00:00Z',
          'day_ends_at': '2026-12-24T21:00:00Z',
          'slots': [],
        },
      ),
    );
    addTearDown(branches.close);
    addTearDown(cart.close);
    addTearDown(checkout.close);
    await branches.settled;
    await cart.settled;
    cart.add(const ProductModel(id: '1', name: 'Coffee', price: 25, image: ''));
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: branches),
          BlocProvider.value(value: cart),
          BlocProvider.value(value: checkout),
        ],
        child: MaterialApp(
          theme: ThemeClass.light(),
          home: const Scaffold(body: CheckoutPageBody()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.pickupSchedule));
    await tester.pumpAndSettle();
    expect(find.text(S.pickupNoSlots), findsOneWidget);
    expect(find.text(S.retry), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(checkout.hasConfirmedPickupSchedule, isFalse);
    await tester.tap(find.text(S.pickupImmediate));
    await tester.pumpAndSettle();
    expect(checkout.hasConfirmedPickupSchedule, isTrue);
    expect(find.text(S.pickupNoSlots), findsNothing);
  });

  for (final language in AppLanguage.values) {
    testWidgets(
      'missing checkout branch opens explicit selection: ${language.code}',
      (tester) async {
        AppLocale.instance.debugSet(language);
        final branches = BranchCubit(repository: _CheckoutBranches());
        final cart = CartCubit(
          cartRepository: LocalCartRepository(),
          catalogRepository: const MockProductRepository(),
        );
        final checkout = CheckoutCubit(
          coupons: _FakeCoupons(),
          addresses: _FakeAddresses(),
          paymentMethods: _FakePaymentMethods(),
          deliveryZoneRepository: _FakeDeliveryZones(),
          orders: _FakeOrders(),
          deferInitialLoad: true,
        );
        addTearDown(branches.close);
        addTearDown(cart.close);
        addTearDown(checkout.close);
        await branches.load();
        await cart.settled;
        cart.add(
          const ProductModel(
            id: 'coffee',
            name: 'Coffee',
            price: 25,
            image: '',
          ),
        );
        await checkout.refreshCheckoutQuote(cart.state.items);
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider.value(value: branches),
              BlocProvider.value(value: cart),
              BlocProvider.value(value: checkout),
            ],
            child: MaterialApp(
              theme: ThemeClass.light(),
              home: const Scaffold(bottomNavigationBar: CheckoutBottomBar()),
            ),
          ),
        );
        expect(find.text(S.checkoutQuoteUnavailable), findsNothing);
        expect(find.text(S.retry), findsNothing);
        await tester.tap(find.text(S.chooseBranch));
        await tester.pumpAndSettle();
        final chosen = branches.state.branches.first;
        expect(find.text(chosen.name), findsOneWidget);
        await tester.tap(find.text(chosen.name));
        await tester.pumpAndSettle();
        expect(branches.state.selected?.id, chosen.id);
        expect(checkout.state.quoteError, isNull);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'empty checkout guides the customer back to the menu without payment actions',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) => CartCubit(
                cartRepository: LocalCartRepository(),
                catalogRepository: MockProductRepository(),
              ),
            ),
            BlocProvider(
              create: (_) => CheckoutCubit(
                coupons: _FakeCoupons(),
                addresses: _FakeAddresses(),
                paymentMethods: _FakePaymentMethods(),
                deliveryZoneRepository: _FakeDeliveryZones(),
                orders: _FakeOrders(),
                branchId: 'branch-1',
              ),
            ),
          ],
          child: MaterialApp(
            theme: ThemeClass.light(),
            home: const CheckoutPage(),
            onGenerateRoute: (settings) {
              expect(settings.name, MainPage.routeName);
              expect(settings.arguments, 'categories');
              return MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('menu destination')),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(S.checkout), findsOneWidget);
      expect(find.text(S.cartEmpty), findsOneWidget);
      expect(find.text(S.cartEmptyHint), findsOneWidget);
      expect(find.text(S.browseMenu), findsOneWidget);
      expect(find.text(S.promoCode), findsNothing);
      expect(find.text(S.signIn), findsNothing);
      expect(find.text(S.proceedToCheckout), findsNothing);
      await expectLater(
        find.byType(CheckoutPage),
        matchesGoldenFile('screenshots/checkout-empty-state-en.png'),
      );

      await tester.tap(find.text(S.browseMenu));
      await tester.pumpAndSettle();
      expect(find.text('menu destination'), findsOneWidget);
    },
  );

  testWidgets('checkout retries a failed server cart read, not an empty cart', (
    tester,
  ) async {
    final repository = _FailingCartRepository();
    final cart = CartCubit(
      cartRepository: repository,
      catalogRepository: const MockProductRepository(),
      userIdProvider: () => 'customer-fixture',
      branchId: 'branch-fixture',
    );
    final checkout = CheckoutCubit(
      coupons: _FakeCoupons(),
      addresses: _FakeAddresses(),
      paymentMethods: _FakePaymentMethods(),
      deliveryZoneRepository: _FakeDeliveryZones(),
      orders: _FakeOrders(),
      branchId: 'branch-fixture',
    );
    addTearDown(cart.close);
    addTearDown(checkout.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cart),
          BlocProvider<CheckoutCubit>.value(value: checkout),
        ],
        child: MaterialApp(
          theme: ThemeClass.light(),
          home: const CheckoutPage(),
        ),
      ),
    );
    await cart.settled;
    await tester.pump();

    expect(find.text(S.cartEmpty), findsNothing);
    expect(find.text(S.couldNotLoadCart), findsOneWidget);
    expect(find.text(S.retry), findsOneWidget);
    expect(find.text(S.proceedToCheckout), findsNothing);

    await tester.tap(find.text(S.retry));
    await cart.settled;
    await tester.pump();
    expect(repository.reads, 2);
  });

  testWidgets(
    'payment method page labels the cached cart amount as an estimate without a current quote',
    (tester) async {
      final cart = CartCubit(
        cartRepository: LocalCartRepository(),
        catalogRepository: const MockProductRepository(),
      );
      final checkout = CheckoutCubit(
        coupons: _FakeCoupons(),
        addresses: _FakeAddresses(),
        paymentMethods: _FakePaymentMethods(),
        deliveryZoneRepository: _FakeDeliveryZones(),
        orders: _FakeOrders(),
        branchId: 'branch-1',
        deferInitialLoad: true,
      );
      final savedCards = SavedCardsCubit();
      addTearDown(cart.close);
      addTearDown(checkout.close);
      addTearDown(savedCards.close);
      await cart.settled;
      cart.add(
        const ProductModel(
          id: 'estimate-test',
          name: 'Coffee',
          price: 25,
          image: '',
        ),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CartCubit>.value(value: cart),
            BlocProvider<CheckoutCubit>.value(value: checkout),
            BlocProvider<SavedCardsCubit>.value(value: savedCards),
          ],
          child: MaterialApp(
            theme: ThemeClass.light(),
            home: const Scaffold(body: PaymentMethodPageBody()),
          ),
        ),
      );
      await tester.pump();

      expect(find.text(S.checkoutEstimatedTotal), findsOneWidget);
      expect(find.text(S.checkoutPriceEstimatePending), findsOneWidget);
      expect(find.text(S.orderFailed), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'returning to checkout retries a quote failure from the old page',
    (tester) async {
      final cart = CartCubit(
        cartRepository: LocalCartRepository(),
        catalogRepository: const MockProductRepository(),
      );
      final checkout = _ReentryCheckoutCubit()..retainQuoteFailure();
      addTearDown(cart.close);
      addTearDown(checkout.close);
      Widget checkoutRoute(BuildContext _) => MultiBlocProvider(
        providers: [
          BlocProvider<CartCubit>.value(value: cart),
          BlocProvider<CheckoutCubit>.value(value: checkout),
        ],
        child: const CheckoutPage(),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeClass.light(),
          navigatorObservers: [AppRouteObserver.instance],
          initialRoute: CheckoutPage.routeName,
          routes: {
            CheckoutPage.routeName: checkoutRoute,
            '/covered-route': (_) =>
                const Scaffold(body: Text('Covered route')),
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(checkout.quoteRetries, [true]);

      checkout.retainQuoteFailure();
      await tester.pump();
      Navigator.of(tester.element(find.byType(CheckoutPage)))
          .pushNamed('/covered-route');
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Covered route'))).pop();
      await tester.pumpAndSettle();

      expect(checkout.quoteRetries, [true, true]);
    },
  );

  testWidgets(
    'contact phone quote rejection shows the phone action, not Retry',
    (tester) async {
      final cart = CartCubit(
        cartRepository: LocalCartRepository(),
        catalogRepository: const MockProductRepository(),
      );
      final checkout = _ReentryCheckoutCubit()
        ..retainQuoteFailure(reason: AppCopy.checkoutContactPhoneRequired);
      addTearDown(cart.close);
      addTearDown(checkout.close);
      await cart.settled;
      cart.add(
        const ProductModel(
          id: 'contact-phone-test-product',
          name: 'Coffee',
          price: 20,
          image: '',
        ),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CartCubit>.value(value: cart),
            BlocProvider<CheckoutCubit>.value(value: checkout),
          ],
          child: MaterialApp(
            theme: ThemeClass.light(),
            home: const Scaffold(bottomNavigationBar: CheckoutBottomBar()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(S.checkoutAddContactPhone), findsOneWidget);
      expect(find.text(S.retry), findsNothing);
      expect(find.text(S.checkoutQuoteUnavailable), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cart state errors do not automatically retry a failed checkout quote',
    (tester) async {
      final cart = CartCubit(
        cartRepository: LocalCartRepository(),
        catalogRepository: const MockProductRepository(),
      );
      final checkout = _ReentryCheckoutCubit();
      addTearDown(cart.close);
      addTearDown(checkout.close);
      await cart.settled;
      cart.add(
        const ProductModel(
          id: 'product-1',
          name: 'Coffee',
          price: 20,
          image: '',
        ),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CartCubit>.value(value: cart),
            BlocProvider<CheckoutCubit>.value(value: checkout),
          ],
          child: MaterialApp(
            theme: ThemeClass.light(),
            home: const CheckoutPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(checkout.quoteRetries, [false]);

      cart.incrementLine(cart.state.items.single.lineId);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(checkout.quoteRetries, [false]);
      expect(checkout.state.quoteLoading, isFalse);
      expect(checkout.state.quoteError, 'failed');
      expect(tester.takeException(), isNull);
    },
  );
}
