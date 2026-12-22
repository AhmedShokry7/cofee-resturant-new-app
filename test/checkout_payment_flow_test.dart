import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:toastification/toastification.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/cart/data/repositories/local_cart_repository.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/addresses/data/model/address_model.dart';
import 'package:new_coffee/features/checkout/data/model/delivery_zone_model.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:new_coffee/features/addresses/data/repositories/address_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/delivery_zone_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/payment_method_bottom_bar.dart';
import 'package:new_coffee/features/coupon/data/model/coupon_model.dart';
import 'package:new_coffee/features/coupon/data/repositories/coupon_repository.dart';
import 'package:new_coffee/features/loyalty/data/repositories/loyalty_repository.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

import 'support/mock_product_repository.dart';
import 'support/toastification_test_setup.dart';
import 'cart_sync_race_test.dart' show RecordingCartRepository;

import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/features/payment/data/model/saved_card_model.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_payment_repository.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_cubit.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/features/auth/data/repositories/demo_mode_repository.dart';

/// The uuid the server stores the order under.
const String serverOrderId = '7c9e6679-7425-40de-944b-e07fc1f90ae7';

/// The number the customer reads on the receipt.
const String orderNumber = 'ORD-2026-000123';

class _FakeOrders implements OrdersRepository {
  _FakeOrders();

  String? receivedCoupon;
  int placeCalls = 0;
  Completer<PlacedOrder>? pendingPlace;

  @override
  Future<List<OrderItemModel>> listOrders({
    OrderStatus? status,
    int limit = 100,
  }) async => const [];

  Future<void> syncCart({
    required String branchId,
    required List<PlaceOrderLine> lines,
  }) async {}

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
  }) async {
    placeCalls++;
    receivedCoupon = couponCode;
    final pending = pendingPlace;
    if (pending != null) return pending.future;
    return PlacedOrder(
      orderId: serverOrderId,
      orderNumber: orderNumber,
      subtotal: 35,
      discountTotal: 0,
      deliveryFee: 0,
      taxTotal: 0,
      grandTotal: 35,
      pointsEarned: 0,
      placedAt: DateTime(2026, 1, 1),
    );
  }

  @override
  Future<void> cancelOrder(String orderId, {String? reason}) async {}

  @override
  Future<List<OrderStatusEvent>> orderHistory(String orderId) async => const [];
}

class _FakeOrdersWithQuote extends _FakeOrders
    implements CheckoutQuoteRepository {
  double quotedPrice = 35;
  final List<int> quoteCartRevisions = <int>[];
  final List<int> placedCartRevisions = <int>[];
  final List<String> placedPaymentMethodCodes = <String>[];

  @override
  Future<CheckoutQuote> quoteCheckout({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String fulfillmentType,
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    required int expectedCartRevision,
  }) async {
    quoteCartRevisions.add(expectedCartRevision);
    return CheckoutQuote(
      subtotal: quotedPrice,
      discountTotal: 0,
      deliveryFee: 0,
      taxTotal: 0,
      grandTotal: quotedPrice,
      currencyCode: 'SAR',
      cartRevision: expectedCartRevision,
    );
  }

  @override
  Future<PlacedOrder> placeOrderWithQuote({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String idempotencyKey,
    required double expectedTotal,
    String fulfillmentType = 'pickup',
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    String? note,
    String? subscriptionRunId,
    DateTime? scheduledPickupAt,
    required int expectedCartRevision,
    required String paymentMethodCode,
  }) {
    placedCartRevisions.add(expectedCartRevision);
    placedPaymentMethodCodes.add(paymentMethodCode);
    return placeOrder(
      branchId: branchId,
      lines: lines,
      idempotencyKey: idempotencyKey,
      fulfillmentType: fulfillmentType,
      deliveryZoneId: deliveryZoneId,
      addressId: addressId,
      couponCode: couponCode,
      note: note,
    );
  }
}

class _FakeMoyasar implements PaymentRepository, MoyasarPaymentOperations {
  _FakeMoyasar({this.verified = true});

  final bool verified;

  final List<String> chargedSavedCardIds = <String>[];
  int prepareCalls = 0;
  int verifyCalls = 0;

  @override
  Future<MoyasarPaymentIntent> preparePayment({
    String? orderId,
    String? subscriptionId,
    double? expectedTotal,
    String? expectedCurrency,
    Map<String, dynamic>? checkoutDraft,
  }) async {
    prepareCalls++;
    return const MoyasarPaymentIntent(
      paymentId: 'pay_123',
      amount: 3500,
      currency: 'SAR',
      description: 'Order',
    );
  }

  @override
  Future<PaymentChargeResult> createSavedCardCharge({
    String? orderId,
    String? subscriptionId,
    double? expectedTotal,
    String? expectedCurrency,
    Map<String, dynamic>? checkoutDraft,
    required String savedCardId,
  }) async {
    chargedSavedCardIds.add(savedCardId);
    return const PaymentChargeResult(chargeId: 'pay_123', status: 'initiated');
  }

  @override
  Future<PaymentVerificationResult> verifyCharge(String chargeId) async {
    verifyCalls++;
    return PaymentVerificationResult(
      chargeId: chargeId,
      status: verified ? 'paid' : 'failed',
      verified: verified,
      orderPaymentStatus: verified ? 'paid' : 'failed',
      finalizedOrder: verified
          ? {
              'order_id': serverOrderId,
              'order_number': orderNumber,
              'payment_status': 'paid',
              'grand_total': 35,
            }
          : null,
    );
  }
}

class _FakeLoyalty implements LoyaltyRepository {
  @override
  Future<LoyaltyCatalog> loadCatalog() async => const LoyaltyCatalog();

  @override
  Future<LoyaltyWallet?> loadWallet() async => null;

  @override
  Future<int> redeemReward({
    required String rewardId,
    String? branchId,
  }) async => 0;
}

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
  Future<List<PaymentMethodModel>> activeMethods() async => const [
    PaymentMethodModel(
      id: 'card-1',
      label: 'Card',
      code: 'card',
      isOnline: true,
    ),
    PaymentMethodModel(id: 'cash-1', label: 'Cash', code: 'cash'),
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

const latte = ProductModel(
  id: '3',
  name: 'Latte',
  category: 'Hot Coffee',
  description: 'd',
  price: 35,
  image: 'x',
);

/// Lets the asynchronous payment work run.
///
/// The payment screen shows a spinner while it waits for the bank, so the
/// tree never settles on its own: the clock is advanced in steps instead.
Future<void> _advance(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

const savedCard = SavedCardModel(
  id: 'card-1',
  brand: CardBrand.visa,
  last4: '4242',
  holder: 'A Customer',
  expiry: '12/30',
);

void main() {
  setUp(resetToastificationForTest);
  tearDown(resetToastificationForTest);

  setUp(() {
    SupabaseService.debugReset();
    AppLocale.instance.debugSet(AppLanguage.english);
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('placed order identity', () {
    test(
      'the order keeps the server id next to the number the customer reads',
      () async {
        final orders = _FakeOrders();
        final checkout = CheckoutCubit(
          coupons: _FakeCoupons(),
          addresses: _FakeAddresses(),
          paymentMethods: _FakePaymentMethods(),
          deliveryZoneRepository: _FakeDeliveryZones(),
          orders: orders,
          branchId: 'branch-1',
          currentUserIdProvider: () => 'user-1',
        );
        addTearDown(checkout.close);
        await checkout.load();

        final placed = await checkout.placeOrder(items: const []);

        expect(placed, isFalse, reason: 'an empty cart is refused');
        expect(checkout.state.lastOrder, isNull);
      },
    );

    test('the last order carries the server id and the order number', () async {
      final orders = _FakeOrders();
      final checkout = CheckoutCubit(
        coupons: _FakeCoupons(),
        addresses: _FakeAddresses(),
        paymentMethods: _FakePaymentMethods(),
        deliveryZoneRepository: _FakeDeliveryZones(),
        orders: orders,
        branchId: 'branch-1',
        currentUserIdProvider: () => 'user-1',
      );
      addTearDown(checkout.close);
      await checkout.load();

      final cart = CartCubit(
        cartRepository: const LocalCartRepository(),
        catalogRepository: MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => 'user-1',
      );
      addTearDown(cart.close);
      await cart.settled;
      cart.add(latte, quantity: 1);
      await cart.flushServerSync();
      await cart.settled;

      final placed = await checkout.placeOrder(items: cart.state.items);

      expect(placed, isTrue);
      expect(checkout.state.lastOrder, isNotNull);
      // The number is the label, the uuid is the key.
      expect(checkout.state.lastOrder!.id, orderNumber);
      expect(checkout.state.lastOrder!.orderId, serverOrderId);
    });
  });

  group('card payment', () {
    Future<
      ({
        CartCubit cart,
        CheckoutCubit checkout,
        CardPaymentCubit charge,
        _FakeMoyasar moyasar,
        _FakeOrdersWithQuote orders,
        RecordingCartRepository cartRepository,
      })
    >
    buildPaymentTree(
      WidgetTester tester, {
      bool verified = true,
      bool withSavedCard = true,
      Duration requestTimeout = const Duration(seconds: 20),
    }) async {
      final moyasar = _FakeMoyasar(verified: verified);
      final orders = _FakeOrdersWithQuote();
      final cartRepository = RecordingCartRepository();
      final cart = CartCubit(
        cartRepository: cartRepository,
        serverWritesEnabled: true,
        catalogRepository: MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => 'user-1',
      );
      final checkout = CheckoutCubit(
        cartCubit: cart,
        coupons: _FakeCoupons(),
        addresses: _FakeAddresses(),
        paymentMethods: _FakePaymentMethods(),
        deliveryZoneRepository: _FakeDeliveryZones(),
        orders: orders,
        branchId: 'branch-1',
        currentUserIdProvider: () => 'user-1',
        requestTimeout: requestTimeout,
      );
      final charge = CardPaymentCubit(repository: moyasar);
      final loyalty = LoyaltyCubit(repository: _FakeLoyalty());

      addTearDown(cart.close);
      addTearDown(checkout.close);
      addTearDown(charge.close);
      addTearDown(loyalty.close);

      await cart.settled;
      cart.add(latte, quantity: 1);
      await cart.flushServerSync();
      await cart.settled;

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CartCubit>.value(value: cart),
            BlocProvider<CheckoutCubit>.value(value: checkout),
            BlocProvider<CardPaymentCubit>.value(value: charge),
            BlocProvider<LoyaltyCubit>.value(value: loyalty),
          ],
          child: ToastificationWrapper(
            child: MaterialApp(
              routes: {
                'paymentSuccessRoute': (context) =>
                    const Scaffold(body: Text('payment-success')),
              },
              home: const Scaffold(body: PaymentMethodBottomBar()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The card method and the stored card, exactly as the payment page
      // leaves them.
      await checkout.load();
      checkout.selectPaymentMethod(
        const PaymentMethodModel(
          id: 'card-1',
          label: 'Card',
          code: 'card',
          isOnline: true,
        ),
      );
      if (withSavedCard) {
        checkout.selectSavedCard(savedCard);
      }
      // The real payment page owns the quote: CheckoutPageBody listens to the
      // cart and the checkout cubits and refreshes the quote on every change
      // (checkout_page_body.dart:39-52). This tree mounts the bottom bar alone,
      // so it has to make the same call — the bar refuses to confirm without a
      // priced quote, and that refusal is the product's, not a bug.
      await checkout.refreshCheckoutQuote(cart.state.items);
      await tester.pumpAndSettle();

      return (
        cart: cart,
        checkout: checkout,
        charge: charge,
        moyasar: moyasar,
        orders: orders,
        cartRepository: cartRepository,
      );
    }

    for (final online in [true, false]) {
      testWidgets(
        'a changed price requires confirmation again (online: $online)',
        (tester) async {
          final tree = await buildPaymentTree(tester);
          if (!online) {
            tree.checkout.selectPaymentMethod(
              const PaymentMethodModel(
                id: 'cash-1',
                label: 'Cash',
                code: 'cash',
              ),
            );
          }
          expect(tree.checkout.state.checkoutQuote?.grandTotal, 35);
          tree.orders.quotedPrice = 36;
          await tester.tap(find.text('Confirm Payment'));
          await _advance(tester);
          expect(tree.checkout.state.checkoutQuote?.grandTotal, 36);
          expect(tree.moyasar.chargedSavedCardIds, isEmpty);
          expect(tree.orders.placedCartRevisions, isEmpty);
          expect(tree.cart.state.items, isNotEmpty);
        },
      );
    }

    testWidgets('starting Moyasar checkout does not insert an order', (
      tester,
    ) async {
      final tree = await buildPaymentTree(tester, verified: false);
      expect(tree.checkout.state.selectedSavedCard?.id, 'card-1');
      expect(
        await tree.checkout.createMoyasarCheckoutDraft(tree.cart.state.items),
        containsPair('payment_method_code', 'card'),
      );

      await tester.tap(find.text('Confirm Payment'));
      await _advance(tester);

      expect(tree.orders.placeCalls, 0);
      expect(tree.moyasar.chargedSavedCardIds, ['card-1']);
      expect(tree.moyasar.verifyCalls, 1);
      expect(tree.cart.state.items, isNotEmpty);
    });

    testWidgets(
      'new payment drafts refresh a server cart revision reset after checkout',
      (tester) async {
        final tree = await buildPaymentTree(tester);
        expect(tree.checkout.state.demoModeAuthorized, isFalse);
        expect(tree.cart.serverRevision, 1);
        final serverReads = tree.cartRepository.fetches;
        tree.cartRepository.setServerRevisionForTesting(7);

        final draft = await tree.checkout.createMoyasarCheckoutDraft(
          tree.cart.state.items,
        );

        expect(tree.cartRepository.fetches, greaterThan(serverReads));
        expect(tree.cart.serverRevision, 7);
        expect(draft['cart_revision'], 7);
        expect(tree.orders.placeCalls, 0);
        expect(tree.cart.state.items, hasLength(1));
      },
    );

    testWidgets(
      'COD refreshes the server cart revision before placing the order',
      (tester) async {
        final tree = await buildPaymentTree(tester);
        tree.checkout.selectPaymentMethod(
          const PaymentMethodModel(id: 'cash-1', label: 'Cash', code: 'cash'),
        );
        tree.cartRepository.setServerRevisionForTesting(7);

        await tester.tap(find.text('Confirm Payment'));
        await _advance(tester);

        // The cart is cleared and revisioned once more after the successful
        // order; the quote and placement must have used the fresh revision.
        expect(tree.cart.serverRevision, 8);
        expect(tree.orders.quoteCartRevisions.last, 7);
        expect(tree.orders.placedCartRevisions, [7]);
        expect(tree.orders.placedPaymentMethodCodes, ['cash']);
        expect(tree.orders.placeCalls, 1);
        expect(find.text('payment-success'), findsOneWidget);
      },
    );

    testWidgets(
      'a stalled confirmation stops loading and allows a safe retry',
      (tester) async {
        final tree = await buildPaymentTree(
          tester,
          requestTimeout: const Duration(milliseconds: 10),
        );
        tree.checkout.selectPaymentMethod(
          const PaymentMethodModel(id: 'cash-1', label: 'Cash', code: 'cash'),
        );
        tree.orders.pendingPlace = Completer<PlacedOrder>();

        await tester.tap(find.text('Confirm Payment'));
        await tester.pump();
        expect(find.text(S.confirmingOrder), findsOneWidget);
        await _advance(tester);

        expect(tree.checkout.state.isPlacingOrder, isFalse);
        expect(tree.checkout.state.orderErrorCopy, S.checkoutRequestTimedOut);
        expect(find.text(S.checkoutRequestTimedOut), findsOneWidget);
        expect(find.text(S.confirmingOrder), findsNothing);
        expect(find.text(S.confirmPayment), findsOneWidget);

        tree.orders.pendingPlace!.complete(
          PlacedOrder(
            orderId: serverOrderId,
            orderNumber: orderNumber,
            subtotal: 35,
            discountTotal: 0,
            deliveryFee: 0,
            taxTotal: 0,
            grandTotal: 35,
            pointsEarned: 0,
            placedAt: DateTime(2026, 1, 1),
          ),
        );
      },
    );

    testWidgets('server-reconciled checkout never deletes a newer cart', (
      tester,
    ) async {
      final tree = await buildPaymentTree(tester);
      final purchased = tree.cart.state.items;
      final before = tree.cartRepository.writes.length;
      tree.cartRepository.setServerRevisionForTesting(8);
      tree.cart.completePurchase(purchased, reconciled: true);
      await _advance(tester);
      expect(tree.cart.state.items, hasLength(1));
      expect(tree.cart.serverRevision, 8);
      expect(tree.cartRepository.writes, hasLength(before));
      tree.cart.incrementLine(tree.cart.state.items.first.lineId);
      tree.cart.completePurchase(purchased, reconciled: true);
      expect(
        tree.cart.state.items.single.quantity,
        purchased.single.quantity + 1,
      );
      await tree.cart.flushServerSync();
    });

    testWidgets('a verified charge empties the cart and confirms the order', (
      tester,
    ) async {
      final tree = await buildPaymentTree(tester);

      await tester.tap(find.text('Confirm Payment'));
      await _advance(tester);

      // A saved-card charge without a 3DS redirect is verified immediately.
      expect(tree.orders.placeCalls, 0);
      expect(tree.moyasar.verifyCalls, 1);
      expect(tree.cart.state.items, isEmpty);
      expect(find.text('payment-success'), findsOneWidget);
      // The emptied cart is mirrored to the server; the timer it armed must
      // not outlive the test.
      await tree.cart.flushServerSync();
    });

    testWidgets('a charge that is not verified keeps the cart', (tester) async {
      final tree = await buildPaymentTree(tester, verified: false);

      await tester.tap(find.text('Confirm Payment'));
      await _advance(tester);

      expect(tree.moyasar.verifyCalls, 1);
      expect(tree.orders.placeCalls, 0);
      expect(tree.cart.state.items, isNotEmpty);
      expect(find.text('payment-success'), findsNothing);
    });

    testWidgets('a saved card is only used for a card method', (tester) async {
      final tree = await buildPaymentTree(tester);

      tree.checkout.selectPaymentMethod(
        const PaymentMethodModel(id: 'cash-1', label: 'Cash', code: 'cash'),
      );
      await tester.pumpAndSettle();

      expect(tree.checkout.state.selectedPaymentMethod?.code, 'cash');
      expect(tree.checkout.state.selectedSavedCard, isNull);
    });

    test('authorized demo checkout creates no live order or payment', () async {
      final calls = <String>[];
      final client = SupabaseClient(
        'https://demo-checkout.test.supabase.co',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          final rpc = request.url.pathSegments.last;
          calls.add(rpc);
          if (rpc == 'customer_verification_policy') {
            return http.Response(
              jsonEncode({
                'mode': 'email_first',
                'version': 2,
                'demo': {'enabled': true, 'authorized': true},
              }),
              200,
              request: request,
            );
          }
          if (rpc == 'create_demo_customer_workflow') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['p_workflow_type'], 'checkout');
            expect(
              (body['p_payload'] as Map)['payment_method'],
              'sandbox_online',
            );
            return http.Response(
              jsonEncode({
                'demo': true,
                'workflow_id': '00000000-0000-4000-8000-000000000010',
                'reference': 'DEMO-CHECKOUT',
                'status': 'simulated',
              }),
              200,
              request: request,
            );
          }
          return http.Response('unexpected RPC $rpc', 404, request: request);
        }),
      );
      final orders = _FakeOrdersWithQuote();
      final cart = CartCubit(
        cartRepository: RecordingCartRepository(),
        serverWritesEnabled: true,
        catalogRepository: MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => 'demo-user',
      );
      final checkout = CheckoutCubit(
        coupons: _FakeCoupons(),
        addresses: _FakeAddresses(),
        paymentMethods: _FakePaymentMethods(),
        deliveryZoneRepository: _FakeDeliveryZones(),
        orders: orders,
        cartCubit: cart,
        branchId: 'branch-1',
        currentUserIdProvider: () => 'demo-user',
        demoModeRepository: DemoModeRepository(client: client),
        deferInitialLoad: true,
      );
      try {
        await cart.settled;
        await checkout.load();
        expect(checkout.state.demoModeAuthorized, isTrue);
        expect(checkout.state.paymentMethods.map((method) => method.code), [
          'demo_cash',
          'demo_sandbox',
        ]);
        cart.add(latte, quantity: 1);
        await cart.flushServerSync();
        await cart.settled;
        await checkout.refreshCheckoutQuote(cart.state.items);
        checkout.selectPaymentMethod(
          checkout.state.paymentMethods.singleWhere(
            (method) => method.code == 'demo_sandbox',
          ),
        );

        final result = await checkout.completeDemoCheckout(
          items: cart.state.items,
          paymentMethodCode: 'demo_sandbox',
        );

        expect(result?['status'], 'simulated');
        expect(orders.placeCalls, 0);
        expect(calls.last, 'create_demo_customer_workflow');
        expect(calls, isNot(contains('create_moyasar_checkout_draft')));
      } finally {
        await checkout.close();
        await cart.close();
        await client.dispose();
      }
    });
  });
}
