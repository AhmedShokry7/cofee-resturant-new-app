import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/locale/app_copy.dart';
import 'package:new_coffee/features/cart/data/model/cart_line.dart';
import 'package:new_coffee/features/cart/data/model/cart_snapshot.dart';
import 'package:new_coffee/features/cart/data/repositories/cart_repository.dart';
import 'package:new_coffee/features/cart/data/repositories/local_cart_repository.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/addresses/data/model/address_model.dart';
import 'package:new_coffee/features/checkout/data/model/delivery_zone_model.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';
import 'package:new_coffee/features/addresses/data/repositories/address_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/delivery_zone_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/pickup_schedule_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/shipping_addresses_page_body.dart';

import 'support/toastification_test_setup.dart';

import 'package:new_coffee/features/coupon/data/model/coupon_model.dart';
import 'package:new_coffee/features/coupon/data/repositories/coupon_repository.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';

import 'support/mock_product_repository.dart';

ProductModel _product(String id) =>
    ProductModel(id: id, name: id, price: 25, image: 'assets/images/p.png');

class _FakeCoupons implements CouponRepository {
  _FakeCoupons({
    this.result,
    this.error,
    this.syncError,
    this.breakdown = const [],
    this.breakdownError,
  });

  final ValidatedCoupon Function(String code, double subtotal)? result;

  /// Per-line attribution the fake server hands back on apply.
  List<CouponLineDiscount> breakdown;
  Object? error;
  Object? syncError;
  Object? breakdownError;
  int calls = 0;
  int cartValidationCalls = 0;
  List<PlaceOrderLine>? validatedCartLines;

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
  }) async {
    final failure = breakdownError;
    if (failure != null) throw failure;
    return breakdown;
  }

  @override
  Future<ValidatedCoupon> validate({
    required String code,
    required double subtotal,
    String? branchId,
  }) async {
    calls++;
    if (error != null) throw error!;
    final build = result;
    if (build == null) throw UnimplementedError();
    return build(code, subtotal);
  }

  @override
  Future<ValidatedCoupon> validateForCart({
    required String code,
    required double subtotal,
    required String branchId,
    required List<PlaceOrderLine> lines,
    required int? expectedCartRevision,
  }) {
    cartValidationCalls++;
    validatedCartLines = lines;
    if (syncError != null) throw syncError!;
    return validate(code: code, subtotal: subtotal, branchId: branchId);
  }
}

/// Answers coupon validations only when the test completes them, so a test can
/// control the order two in-flight validations finish in.
class _DeferredCoupons implements CouponRepository {
  final List<Completer<ValidatedCoupon>> pending = [];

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
  }) {
    final completer = Completer<ValidatedCoupon>();
    pending.add(completer);
    return completer.future;
  }

  @override
  Future<ValidatedCoupon> validateForCart({
    required String code,
    required double subtotal,
    required String branchId,
    required List<PlaceOrderLine> lines,
    required int? expectedCartRevision,
  }) => validate(code: code, subtotal: subtotal, branchId: branchId);
}

class _FakeAddresses implements AddressRepository {
  _FakeAddresses([this.addresses = const []]);

  List<AddressModel> addresses;

  /// When non-null, `setDefaultAddress` throws this error. Defaults to null,
  /// i.e. success, so existing tests keep passing.
  Object? setDefaultError;
  Object? listError;

  int setDefaultCalls = 0;

  @override
  Future<List<AddressModel>> listAddresses() async {
    final failure = listError;
    if (failure != null) throw failure;
    return addresses;
  }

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
  Future<void> setDefaultAddress(String id) async {
    setDefaultCalls++;
    final error = setDefaultError;
    if (error != null) throw error;
  }

  @override
  Future<void> removeAddress(String id) async {}
}

class _DeferredAddresses extends _FakeAddresses {
  final List<Completer<List<AddressModel>>> pending = [];

  @override
  Future<List<AddressModel>> listAddresses() {
    final completer = Completer<List<AddressModel>>();
    pending.add(completer);
    return completer.future;
  }
}

class _FakePaymentMethods implements PaymentMethodRepository {
  _FakePaymentMethods([this.methods = const []]);

  final List<PaymentMethodModel> methods;

  @override
  Future<List<PaymentMethodModel>> activeMethods() async => methods;
}

class _DeferredPaymentMethods implements PaymentMethodRepository {
  final Completer<List<PaymentMethodModel>> pending =
      Completer<List<PaymentMethodModel>>();
  final Completer<void> requested = Completer<void>();

  @override
  Future<List<PaymentMethodModel>> activeMethods() {
    if (!requested.isCompleted) requested.complete();
    return pending.future;
  }
}

class _DeferredBreakdownCoupons extends _FakeCoupons {
  _DeferredBreakdownCoupons({super.result});

  final Completer<List<CouponLineDiscount>> pendingBreakdown =
      Completer<List<CouponLineDiscount>>();

  @override
  Future<List<CouponLineDiscount>> lineBreakdown({
    required String code,
    required String branchId,
    required double subtotal,
    required List<PlaceOrderLine> lines,
  }) => pendingBreakdown.future;
}

class _FakeDeliveryZones implements DeliveryZoneRepository {
  _FakeDeliveryZones([this.zones = const []]);

  final List<DeliveryZone> zones;

  @override
  Future<List<DeliveryZone>> zonesForBranch(String branchId) async => zones;
  @override
  Future<List<DeliveryZone>> zonesForPoint({
    required String branchId,
    required double latitude,
    required double longitude,
  }) async => zones;
}

class _DeferredDeliveryZones implements DeliveryZoneRepository {
  final Map<String, List<Completer<List<DeliveryZone>>>> pending = {};
  final Map<String, Completer<void>> requested = {};

  Future<void> waitForRequest(String branchId) =>
      requested.putIfAbsent(branchId, Completer<void>.new).future;

  @override
  Future<List<DeliveryZone>> zonesForBranch(String branchId) {
    final completer = Completer<List<DeliveryZone>>();
    pending.putIfAbsent(branchId, () => []).add(completer);
    final signal = requested.putIfAbsent(branchId, Completer<void>.new);
    if (!signal.isCompleted) signal.complete();
    return completer.future;
  }

  @override
  Future<List<DeliveryZone>> zonesForPoint({
    required String branchId,
    required double latitude,
    required double longitude,
  }) async => const [];
}

class _DeferredPointDeliveryZones extends _FakeDeliveryZones {
  _DeferredPointDeliveryZones(super.zones);

  final List<Completer<List<DeliveryZone>>> pendingPoints = [];

  @override
  Future<List<DeliveryZone>> zonesForPoint({
    required String branchId,
    required double latitude,
    required double longitude,
  }) {
    final completer = Completer<List<DeliveryZone>>();
    pendingPoints.add(completer);
    return completer.future;
  }
}

class _ThrowingDeliveryZones implements DeliveryZoneRepository {
  _ThrowingDeliveryZones(this.failure);

  final DeliveryZonesFailure failure;

  @override
  Future<List<DeliveryZone>> zonesForBranch(String branchId) async =>
      throw DeliveryZonesException(failure);

  @override
  Future<List<DeliveryZone>> zonesForPoint({
    required String branchId,
    required double latitude,
    required double longitude,
  }) async => throw DeliveryZonesException(failure);
}

class _FakeOrders implements OrdersRepository {
  _FakeOrders({
    this.result,
    this.error,
    this.syncError,
    this.failFirstAfterCommit = false,
  });

  final PlacedOrder? result;
  Object? error;
  final Object? syncError;
  final bool failFirstAfterCommit;

  String? branchId;
  List<PlaceOrderLine>? lines;
  String? fulfillmentType;
  String? deliveryZoneId;
  String? addressId;
  String? couponCode;

  int syncCount = 0;
  List<PlaceOrderLine>? syncedLines;
  final List<String> idempotencyKeys = [];
  final Map<String, PlacedOrder> committedByKey = {};
  int placeCalls = 0;
  Completer<PlacedOrder>? pendingPlace;

  Future<void> syncCart({
    required String branchId,
    required List<PlaceOrderLine> lines,
  }) async {
    syncCount++;
    syncedLines = lines;
    if (syncError != null) throw syncError!;
  }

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
    idempotencyKeys.add(idempotencyKey);
    this.branchId = branchId;
    this.lines = lines;
    this.fulfillmentType = fulfillmentType;
    this.deliveryZoneId = deliveryZoneId;
    this.addressId = addressId;
    this.couponCode = couponCode;
    final committed = committedByKey[idempotencyKey];
    if (committed != null) return committed;
    if (pendingPlace != null) return pendingPlace!.future;
    if (error != null) throw error!;
    if (failFirstAfterCommit && placeCalls == 1) {
      // The fake records the committed result, then simulates losing its reply.
      committedByKey[idempotencyKey] = result!;
      throw StateError('response lost after server commit');
    }
    return committedByKey[idempotencyKey] = result!;
  }

  @override
  Future<List<OrderItemModel>> listOrders({
    OrderStatus? status,
    int limit = 100,
  }) async => const [];

  @override
  Future<void> cancelOrder(String orderId, {String? reason}) async {}

  @override
  Future<List<OrderStatusEvent>> orderHistory(String orderId) async => const [];
}

class _FailedQuoteOrders extends _FakeOrders
    implements CheckoutQuoteRepository {
  _FailedQuoteOrders({this.firstQuoteError, this.failFirstQuote = true});

  final Object? firstQuoteError;
  final bool failFirstQuote;
  int quoteCalls = 0;
  final List<int> expectedRevisions = [];
  final List<String?> quoteCouponCodes = [];
  Completer<void>? quoteGate;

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
    quoteCalls++;
    expectedRevisions.add(expectedCartRevision);
    quoteCouponCodes.add(couponCode);
    await quoteGate?.future;
    if (failFirstQuote && quoteCalls == 1) {
      throw firstQuoteError ?? StateError('private database quote details');
    }
    return CheckoutQuote(
      subtotal: 25,
      discountTotal: 0,
      deliveryFee: 0,
      taxTotal: 0,
      grandTotal: 25,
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
  }) => placeOrder(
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

class _DeferredQuoteOrders extends _FailedQuoteOrders {
  final List<Completer<CheckoutQuote>> pending = [];

  @override
  Future<CheckoutQuote> quoteCheckout({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String fulfillmentType,
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    required int expectedCartRevision,
  }) {
    final completer = Completer<CheckoutQuote>();
    pending.add(completer);
    return completer.future;
  }
}

PlacedOrder _placed({double deliveryFee = 0}) => PlacedOrder(
  orderId: 'oid-1',
  orderNumber: 'ORD-1',
  subtotal: 40,
  discountTotal: 0,
  deliveryFee: deliveryFee,
  taxTotal: 0,
  grandTotal: 40 + deliveryFee,
  pointsEarned: 4,
  placedAt: DateTime(2026, 1, 1),
);

const _zone = DeliveryZone(
  id: 'zone-1',
  nameAr: 'منطقة',
  nameEn: 'Zone',
  deliveryFee: 25,
  minOrderAmount: 0,
);

const _address = AddressModel(
  id: 'addr-1',
  label: 'Home',
  details: '1 Test Street',
);

CheckoutCubit _cubit(
  _FakeOrders orders, {
  String? branchId,
  String? Function()? currentUserIdProvider,
  List<DeliveryZone> zones = const [],
  List<AddressModel> addresses = const [],
  DeliveryZoneRepository? deliveryZones,
  CouponRepository? coupons,
  PickupScheduleRepository? pickupScheduleRepository,
  _FakeAddresses? addressesRepository,
  PaymentMethodRepository? paymentMethodRepository,
  List<PaymentMethodModel> paymentMethods = const [],
  CartCubit? cartCubit,
  bool deferInitialLoad = false,
  Duration requestTimeout = const Duration(seconds: 20),
  DateTime Function()? pickupClock,
}) {
  return CheckoutCubit(
    coupons: coupons ?? _FakeCoupons(),
    addresses: addressesRepository ?? _FakeAddresses(addresses),
    paymentMethods:
        paymentMethodRepository ?? _FakePaymentMethods(paymentMethods),
    deliveryZoneRepository: deliveryZones ?? _FakeDeliveryZones(zones),
    orders: orders,
    currentUserIdProvider: currentUserIdProvider ?? () => 'test-user',
    branchId: branchId,
    cartCubit: cartCubit,
    pickupScheduleRepository: pickupScheduleRepository,
    pickupClock: pickupClock ?? () => DateTime.utc(2026, 12, 23),
    deferInitialLoad: deferInitialLoad,
    requestTimeout: requestTimeout,
  );
}

CartItem _line(
  String id, {
  int quantity = 1,
  String note = '',
  List<String> options = const [],
}) => CartItem(
  product: _product(id),
  quantity: quantity,
  note: note,
  optionValueIds: options,
);

class _RevisionCartRepository implements CartRepository {
  Completer<void>? fetchGate;
  List<CartLine> lines = const [
    CartLine(productId: '1', quantity: 1, unitPrice: 25),
  ];

  @override
  Future<CartSnapshot?> fetchSnapshot({required String branchId}) async {
    await fetchGate?.future;
    return CartSnapshot(cartId: 'cart-1', revision: 4, lines: lines);
  }

  @override
  Future<CartSnapshot> replaceSnapshot({
    required String branchId,
    required int expectedRevision,
    required String operationId,
    required List<CartLine> lines,
  }) => throw StateError('This test does not mutate the cart.');
}

class _FailingCartSyncCubit extends CartCubit {
  _FailingCartSyncCubit()
    : super(
        cartRepository: const LocalCartRepository(),
        catalogRepository: const MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => null,
        serverWritesEnabled: false,
      );

  int flushCalls = 0;

  @override
  CartState get state => CartState(items: [_line('1')]);

  @override
  bool get hasPendingServerChanges => true;

  @override
  Future<void> flushServerSync() async {
    flushCalls++;
    throw StateError('temporary server cart sync failure');
  }
}

class _LoadingCartCubit extends CartCubit {
  _LoadingCartCubit()
    : super(
        cartRepository: _RevisionCartRepository(),
        catalogRepository: const MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => 'test-user',
        serverWritesEnabled: false,
      );

  void setLoading(bool loading) =>
      emit(CartState(items: state.items, isLoading: loading));
}

ValidatedCoupon _validated(
  String code, {
  required double discount,
  required double subtotal,
}) => ValidatedCoupon(
  coupon: CouponModel(id: 'coupon-$code', code: code),
  discount: discount,
  subtotal: subtotal,
);

Map<String, dynamic> _todayResponse(List<dynamic> slots) => {
  'service_date': '2026-12-23',
  'day_starts_at': '2026-12-22T21:00:00Z',
  'day_ends_at': '2026-12-23T21:00:00Z',
  'slots': slots,
};

void main() {
  setUp(resetToastificationForTest);
  tearDown(resetToastificationForTest);

  test('failed pickup-day read remains retryable instead of empty', () async {
    var shouldFail = true;
    final cubit = _cubit(
      _FakeOrders(result: _placed()),
      branchId: 'branch-1',
      deferInitialLoad: true,
      pickupScheduleRepository: PickupScheduleRepository(
        rpc: (_, _) async {
          if (shouldFail) throw StateError('temporary pickup service failure');
          return _todayResponse([]);
        },
      ),
    );

    await cubit.loadPickupDays();
    expect(cubit.state.pickupDaysLoadFailed, isTrue);
    expect(cubit.state.pickupDaysLoading, isFalse);
    expect(cubit.state.pickupAvailableDays, isEmpty);

    shouldFail = false;
    await cubit.loadPickupDays();
    expect(cubit.state.pickupDaysLoadFailed, isFalse);
    expect(cubit.state.pickupDaysLoading, isFalse);
    expect(cubit.state.pickupAvailableDays, [DateTime(2026, 12, 23)]);
    expect(cubit.state.pickupSlots, isEmpty);
    await cubit.close();
  });

  test('late pickup response cannot replace a newer refresh', () async {
    final pending = <Completer<dynamic>>[];
    final cubit = _cubit(
      _FakeOrders(result: _placed()),
      branchId: 'branch-1',
      deferInitialLoad: true,
      pickupScheduleRepository: PickupScheduleRepository(
        rpc: (_, params) {
          final result = Completer<dynamic>();
          pending.add(result);
          return result.future;
        },
      ),
    );
    addTearDown(cubit.close);
    final first = cubit.loadPickupDays();
    final second = cubit.loadPickupDays();
    pending[1].complete(
      _todayResponse([
        {'slot_start': '2026-12-23T14:00:00Z', 'remaining': 2},
      ]),
    );
    await second;
    pending[0].complete(
      _todayResponse([
        {'slot_start': '2026-12-23T09:00:00Z', 'remaining': 2},
      ]),
    );
    await first;
    expect(cubit.state.pickupSlots.single.toUtc().hour, 14);
  });

  test(
    'pickup expires at branch midnight and rejects past or future cached slots',
    () async {
      var now = DateTime.utc(2026, 12, 23, 7);
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        branchId: 'branch-1',
        deferInitialLoad: true,
        pickupClock: () => now,
        pickupScheduleRepository: PickupScheduleRepository(
          rpc: (name, params) async {
            expect(name, 'pickup_schedule_today');
            expect(params, {'p_branch': 'branch-1'});
            return _todayResponse([
              {'slot_start': '2026-12-23T06:00:00Z', 'remaining': 2},
              {
                'slot_start': '2026-12-23T08:00:00Z',
                'local_start': '2026-12-23T11:00:00',
                'remaining': 2,
              },
              {'slot_start': '2026-12-23T09:00:00Z', 'remaining': 0},
              {'slot_start': '2026-12-24T08:00:00Z', 'remaining': 2},
            ]);
          },
        ),
      );
      addTearDown(cubit.close);
      // Even an old screen asking for tomorrow refreshes today's authoritative response.
      await cubit.loadPickupSlots(DateTime(2026, 12, 24));
      expect(cubit.state.pickupAvailableDays, [DateTime(2026, 12, 23)]);
      expect(cubit.state.pickupSlots, hasLength(1));
      final slot = cubit.state.pickupSlots.single;
      expect(cubit.pickupDisplayTime(slot).hour, 11);
      cubit.setScheduledPickup(slot);
      expect(cubit.hasConfirmedPickupSchedule, isTrue);
      now = DateTime.utc(
        2026,
        12,
        23,
        21,
      ); // midnight in Riyadh, independently of device timezone
      expect(cubit.hasConfirmedPickupSchedule, isFalse);
      cubit.setScheduledPickup(null);
      cubit.setScheduledPickup(slot);
      expect(cubit.state.scheduledPickup, isNull);
    },
  );

  test('a scheduled pickup cannot be submitted while its latest slot refresh is pending', () async {
    final day = DateTime(2026, 12, 23);
    final slot = DateTime(2026, 12, 23, 10);
    final pendingSlots = Completer<dynamic>();
    final refreshRequested = Completer<void>();
    var slotCalls = 0;
    final schedule = PickupScheduleRepository(
      rpc: (name, params) {
        if (name != 'pickup_schedule_today') {
          return Future<dynamic>.value(const []);
        }
        slotCalls++;
        if (slotCalls == 1) {
          return Future<dynamic>.value(
            _todayResponse([
              {'slot_start': slot.toUtc().toIso8601String(), 'remaining': 2},
            ]),
          );
        }
        if (!refreshRequested.isCompleted) refreshRequested.complete();
        return pendingSlots.future;
      },
    );
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(
      orders,
      branchId: 'branch-1',
      pickupScheduleRepository: schedule,
      deferInitialLoad: true,
    );
    addTearDown(cubit.close);
    cubit.enablePickupScheduling();
    await cubit.loadPickupSlots(day);
    cubit.setScheduledPickup(slot);
    expect(cubit.hasConfirmedPickupSchedule, isTrue);

    final refresh = cubit.loadPickupSlots(day);
    await refreshRequested.future;
    expect(cubit.hasConfirmedPickupSchedule, isFalse);
    expect(await cubit.placeOrder(items: [_line('p1')]), isFalse);
    expect(orders.placeCalls, 0);
    expect(cubit.state.orderError, AppCopy.pickupScheduleRequired);

    pendingSlots.complete(
      _todayResponse([
        {'slot_start': slot.toUtc().toIso8601String(), 'remaining': 2},
      ]),
    );
    await refresh;
    expect(cubit.hasConfirmedPickupSchedule, isTrue);
  });

  test(
    'delivery-zone timeout is isolated from other checkout loading',
    () async {
      final zones = _DeferredDeliveryZones();
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        branchId: 'branch-1',
        deliveryZones: zones,
        requestTimeout: const Duration(milliseconds: 30),
      );

      final load = cubit.load();
      await cubit.stream.firstWhere((state) => !state.isLoading);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.deliveryZonesLoading, isTrue);
      await load;
      expect(cubit.state.deliveryZonesLoadFailed, isTrue);
      expect(cubit.state.deliveryZonesLoading, isFalse);
      expect(cubit.state.deliveryZonesLoadFailed, isTrue);
      expect(cubit.state.fulfillment, FulfillmentType.pickup);
      await cubit.close();
    },
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('checkout defaults to an available method when the first online method is unsupported', () async {
    final cubit = _cubit(
      _FakeOrders(result: _placed()),
      paymentMethods: const [
        PaymentMethodModel(
          id: 'wallet-unavailable',
          label: 'Unavailable wallet',
          code: 'google_pay',
          isOnline: true,
        ),
        PaymentMethodModel(id: 'cash', label: 'Cash', code: 'cash'),
      ],
    );
    addTearDown(cubit.close);

    await cubit.stream.firstWhere((state) => !state.isLoading);

    expect(cubit.state.selectedPaymentMethod?.id, 'cash');
  });

  test(
    'checkout clears selection when every payment method is unavailable',
    () async {
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        paymentMethods: const [
          PaymentMethodModel(
            id: 'wallet-unavailable',
            label: 'Unavailable wallet',
            code: 'google_pay',
            isOnline: true,
          ),
        ],
      );
      addTearDown(cubit.close);

      await cubit.stream.firstWhere((state) => !state.isLoading);

      expect(cubit.state.selectedPaymentMethod, isNull);
    },
  );

  test('checkout ignores attempts to select an unavailable method', () async {
    final cash = const PaymentMethodModel(
      id: 'cash',
      label: 'Cash',
      code: 'cash',
    );
    final unavailable = const PaymentMethodModel(
      id: 'wallet-unavailable',
      label: 'Unavailable wallet',
      code: 'google_pay',
      isOnline: true,
    );
    final cubit = _cubit(
      _FakeOrders(result: _placed()),
      paymentMethods: [unavailable, cash],
    );
    addTearDown(cubit.close);

    await cubit.stream.firstWhere((state) => !state.isLoading);
    cubit.selectPaymentMethod(unavailable);

    expect(cubit.state.selectedPaymentMethod?.id, 'cash');
  });

  test(
    'checkout keeps a saved-card-only method out of fresh-card selection',
    () async {
      if (!MoyasarCheckoutConfig.isConfigured) return;
      final savedCardOnly = const PaymentMethodModel(
        id: 'card',
        label: 'Card',
        code: 'card',
        isOnline: true,
        requiresSavedCard: true,
      );
      final freshCard = const PaymentMethodModel(
        id: 'mada',
        label: 'mada',
        code: 'mada',
        isOnline: true,
      );
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        paymentMethods: [savedCardOnly, freshCard],
      );
      addTearDown(cubit.close);

      await cubit.stream.firstWhere((state) => !state.isLoading);
      expect(cubit.state.selectedPaymentMethod?.id, 'mada');

      cubit.selectPaymentMethod(savedCardOnly);
      expect(cubit.state.selectedPaymentMethod?.id, 'mada');
    },
  );

  test(
    'checkout keeps the confirmed method fixed until confirmation ends',
    () async {
      final cash = const PaymentMethodModel(
        id: 'cash',
        label: 'Cash',
        code: 'cash',
      );
      final alternate = const PaymentMethodModel(
        id: 'cash-alternate',
        label: 'Alternate cash',
        code: 'cash',
      );
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        paymentMethods: [cash, alternate],
      );
      addTearDown(cubit.close);

      await cubit.stream.firstWhere((state) => !state.isLoading);
      cubit.lockPaymentSelectionForConfirmation();
      cubit.selectPaymentMethod(alternate);
      expect(cubit.state.selectedPaymentMethod?.id, 'cash');

      cubit.releasePaymentSelectionConfirmation();
      cubit.selectPaymentMethod(alternate);
      expect(cubit.state.selectedPaymentMethod?.id, 'cash-alternate');
    },
  );

  test(
    'a forced stale checkout load cannot replace the newest addresses',
    () async {
      final addresses = _DeferredAddresses();
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        addressesRepository: addresses,
      );
      addTearDown(cubit.close);

      // The constructor starts the first load; this starts a newer refresh.
      final newestLoad = cubit.load(force: true);
      expect(addresses.pending, hasLength(2));
      addresses.pending[1].complete([_address]);
      await newestLoad;
      addresses.pending[0].complete(const []);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.addresses.map((address) => address.id), ['addr-1']);
    },
  );

  test(
    'ensureLoaded joins the active checkout load instead of duplicating it',
    () async {
      final addresses = _DeferredAddresses();
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        addressesRepository: addresses,
        deferInitialLoad: true,
      );
      addTearDown(cubit.close);

      final initial = cubit.ensureLoaded();
      final repeated = cubit.ensureLoaded();
      await Future<void>.delayed(Duration.zero);

      expect(addresses.pending, hasLength(1));
      addresses.pending.single.complete([_address]);
      await Future.wait([initial, repeated]);
    },
  );

  test('checkout clears customer data and ignores reads from the previous identity', () async {
    final addresses = _DeferredAddresses();
    final cubit = _cubit(
      _FakeOrders(result: _placed()),
      addressesRepository: addresses,
      deferInitialLoad: true,
    );
    addTearDown(cubit.close);

    final initialLoad = cubit.load();
    await Future<void>.delayed(Duration.zero);
    addresses.pending[0].complete([_address]);
    await initialLoad;
    expect(cubit.state.addresses.single.id, _address.id);

    final oldIdentityRefresh = cubit.load(force: true);
    await Future<void>.delayed(Duration.zero);
    expect(addresses.pending, hasLength(2));

    expect(cubit.applyCustomerIdentityTransition('another-customer'), isTrue);
    expect(cubit.state.addresses, isEmpty);
    expect(cubit.state.selectedAddress, isNull);

    addresses.pending[1].complete([_address]);
    await oldIdentityRefresh;

    expect(cubit.state.addresses, isEmpty);
    expect(cubit.state.selectedAddress, isNull);
  });

  test('ensureLoaded retries a failed checkout load on re-entry', () async {
    final addresses = _FakeAddresses([_address])
      ..listError = StateError('temporary address read failure');
    final cubit = _cubit(
      _FakeOrders(result: _placed()),
      addressesRepository: addresses,
      deferInitialLoad: true,
    );
    addTearDown(cubit.close);

    await cubit.ensureLoaded();
    expect(cubit.state.error, AppCopy.couldNotLoadCheckout);
    addresses.listError = null;
    await cubit.ensureLoaded();

    expect(cubit.state.error, isNull);
    expect(cubit.state.addresses.single.id, _address.id);
  });

  test('unrelated checkout refresh does not invalidate an in-flight pickup slot read', () async {
    final paymentMethods = _DeferredPaymentMethods();
    final slotsResponse = Completer<dynamic>();
    final slotsRequested = Completer<void>();
    final schedule = PickupScheduleRepository(
      rpc: (name, params) {
        if (name == 'pickup_schedule_today') {
          if (!slotsRequested.isCompleted) slotsRequested.complete();
          return slotsResponse.future;
        }
        return Future<dynamic>.value(const []);
      },
    );
    final cubit = _cubit(
      _FakeOrders(result: _placed()),
      branchId: 'branch-1',
      deferInitialLoad: true,
      paymentMethodRepository: paymentMethods,
      pickupScheduleRepository: schedule,
    );
    addTearDown(cubit.close);
    final day = DateTime(2026, 12, 23);
    final slotRequest = cubit.loadPickupSlots(day);
    await slotsRequested.future;

    final load = cubit.load();
    await paymentMethods.requested.future;
    await Future<void>.delayed(Duration.zero);
    paymentMethods.pending.complete(const []);
    await load;

    slotsResponse.complete(
      _todayResponse([
        {
          'slot_start': DateTime(2026, 12, 23, 10).toUtc().toIso8601String(),
          'remaining': 2,
        },
      ]),
    );
    await slotRequest;

    expect(cubit.state.pickupSlots, hasLength(1));
    expect(cubit.state.pickupSlotsLoading, isFalse);
    expect(cubit.state.pickupSlotsLoadFailed, isFalse);
  });

  test(
    'checkout refresh preserves still-valid address and payment choices',
    () async {
      const secondAddress = AddressModel(
        id: 'addr-2',
        label: 'Work',
        details: '2 Test Street',
      );
      const cash = PaymentMethodModel(id: 'cash', label: 'Cash', code: 'cash');
      const card = PaymentMethodModel(
        id: 'card',
        label: 'Card',
        code: 'mada',
        isOnline: true,
      );
      final addresses = _FakeAddresses([_address, secondAddress]);
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        branchId: 'branch-1',
        addressesRepository: addresses,
        paymentMethods: const [card, cash],
      );
      addTearDown(cubit.close);
      await cubit.stream.firstWhere((state) => !state.isLoading);

      cubit.selectAddress(secondAddress);
      cubit.selectPaymentMethod(cash);
      await cubit.load(force: true);

      expect(cubit.state.selectedAddress?.id, 'addr-2');
      expect(cubit.state.selectedPaymentMethod?.id, 'cash');
    },
  );

  test(
    'delivery zone selection survives a same-branch checkout refresh',
    () async {
      const otherZone = DeliveryZone(
        id: 'zone-2',
        nameAr: 'منطقة ٢',
        nameEn: 'Zone 2',
        deliveryFee: 18,
      );
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        branchId: 'branch-1',
        zones: const [_zone, otherZone],
        deferInitialLoad: true,
      );
      addTearDown(cubit.close);
      await cubit.load();

      cubit.selectDeliveryZone(otherZone);
      await cubit.load(force: true);

      expect(cubit.state.selectedDeliveryZone?.id, otherZone.id);
      expect(
        cubit.state.selectedDeliveryZone?.deliveryFee,
        otherZone.deliveryFee,
      );
    },
  );

  test(
    'missing branch is an incomplete checkout, not a failed price request',
    () async {
      final cart = _FailingCartSyncCubit();
      addTearDown(cart.close);
      final orders = _FailedQuoteOrders(failFirstQuote: false);
      final checkout = _cubit(orders, cartCubit: cart);
      addTearDown(checkout.close);
      await checkout.refreshCheckoutQuote(cart.state.items);
      expect(checkout.state.quoteError, isNull);
      expect(checkout.state.quoteLoading, isFalse);
      expect(cart.flushCalls, 0);
      expect(orders.quoteCalls, 0);
    },
  );

  test('cart loading does not pin a quote failure before branch hydration finishes', () async {
    final cart = _LoadingCartCubit();
    addTearDown(cart.close);
    await cart.settled;
    final orders = _FailedQuoteOrders(failFirstQuote: false);
    final checkout = _cubit(orders, cartCubit: cart, branchId: 'branch-1');
    addTearDown(checkout.close);
    cart.setLoading(true);
    await checkout.refreshCheckoutQuote(cart.state.items);
    expect(checkout.state.quoteError, isNull);
    expect(orders.quoteCalls, 0);
    cart.setLoading(false);
    await checkout.refreshCheckoutQuote(cart.state.items);
    expect(orders.quoteCalls, 1);
    expect(checkout.hasCurrentQuote(cart.state.items), isTrue);
  });

  test('a background cart refresh never emits a failed quote while its revision is loading', () async {
    final repository = _RevisionCartRepository();
    final cart = CartCubit(
      cartRepository: repository,
      catalogRepository: const MockProductRepository(),
      branchId: 'branch-1',
      userIdProvider: () => 'test-user',
      serverWritesEnabled: false,
    );
    addTearDown(cart.close);
    await cart.settled;
    final orders = _FailedQuoteOrders(failFirstQuote: false);
    final checkout = _cubit(orders, cartCubit: cart, branchId: 'branch-1');
    addTearDown(checkout.close);
    await checkout.refreshCheckoutQuote(cart.state.items);
    expect(checkout.hasCurrentQuote(cart.state.items), isTrue);
    final gate = Completer<void>();
    repository.fetchGate = gate;
    final refresh = cart.load();
    await Future<void>.delayed(Duration.zero);
    await checkout.refreshCheckoutQuote(cart.state.items);
    final transientError = checkout.state.quoteError;
    gate.complete();
    await refresh;
    expect(
      transientError,
      isNull,
      reason: 'A reconnect read has no failed quote to report.',
    );
    await checkout.refreshCheckoutQuote(cart.state.items);
    expect(checkout.hasCurrentQuote(cart.state.items), isTrue);
    expect(checkout.state.quoteError, isNull);
  });

  test('a quote finishing during cart hydration is deferred without a transient error', () async {
    final repository = _RevisionCartRepository();
    final cart = CartCubit(
      cartRepository: repository,
      catalogRepository: const MockProductRepository(),
      branchId: 'branch-1',
      userIdProvider: () => 'test-user',
      serverWritesEnabled: false,
    );
    addTearDown(cart.close);
    await cart.settled;
    final quoteGate = Completer<void>();
    final orders = _FailedQuoteOrders(failFirstQuote: false)
      ..quoteGate = quoteGate;
    final checkout = _cubit(orders, cartCubit: cart, branchId: 'branch-1');
    addTearDown(checkout.close);
    final pendingQuote = checkout.refreshCheckoutQuote(cart.state.items);
    await Future<void>.delayed(Duration.zero);
    final cartGate = Completer<void>();
    repository.fetchGate = cartGate;
    final refresh = cart.load();
    quoteGate.complete();
    await pendingQuote;
    final transientError = checkout.state.quoteError;
    cartGate.complete();
    await refresh;
    expect(transientError, isNull);
    await checkout.refreshCheckoutQuote(cart.state.items);
    expect(checkout.hasCurrentQuote(cart.state.items), isTrue);
  });

  for (final scenario in [
    'cart refresh',
    'branch switch',
    'reordered cart refresh',
  ]) {
    final switchingBranch = scenario == 'branch switch';
    final reordering = scenario == 'reordered cart refresh';
    test(
      'a coupon applied during $scenario waits for its authoritative revision',
      () async {
        final repository = _RevisionCartRepository();
        if (reordering) {
          repository.lines = const [
            CartLine(productId: '1', quantity: 1, unitPrice: 25),
            CartLine(productId: '3', quantity: 1, unitPrice: 35),
          ];
        }
        final cart = CartCubit(
          cartRepository: repository,
          catalogRepository: const MockProductRepository(),
          branchId: 'branch-1',
          userIdProvider: () => 'test-user',
          serverWritesEnabled: switchingBranch,
        );
        addTearDown(cart.close);
        await cart.settled;
        final coupons = _FakeCoupons(
          result: (code, subtotal) => ValidatedCoupon(
            coupon: CouponModel(id: 'coupon-1', code: code),
            discount: 2.5,
            subtotal: subtotal,
            cartRevision: 4,
          ),
        );
        final checkout = _cubit(
          _FakeOrders(result: _placed()),
          cartCubit: cart,
          coupons: coupons,
          branchId: 'branch-1',
        );
        addTearDown(checkout.close);
        final cartSubscription = cart.stream.listen((state) {
          checkout.onCartChanged(state.items);
        });
        addTearDown(cartSubscription.cancel);
        final failures = <AppCopy?>[];
        final subscription = checkout.stream.listen((state) {
          if (state.couponError != null) failures.add(state.couponError);
        });
        addTearDown(subscription.cancel);
        final gate = Completer<void>();
        repository.fetchGate = gate;
        if (reordering) repository.lines = repository.lines.reversed.toList();
        if (switchingBranch) checkout.setBranch('branch-2');
        final refresh = switchingBranch
            ? cart.setBranch('branch-2')
            : cart.load();
        final applying = checkout.applyCoupon(
          'WELCOME',
          items: cart.state.items,
        );
        await Future<void>.delayed(Duration.zero);
        final waiting = checkout.state.isApplyingCoupon;
        final earlyValidations = coupons.cartValidationCalls;
        gate.complete();
        await refresh;
        final applied = await applying;
        expect(waiting, isTrue);
        expect(earlyValidations, 0);
        expect(applied, isTrue);
        expect(failures, isEmpty);
        expect(checkout.state.appliedCoupon?.cartRevision, 4);
      },
    );
  }

  test('a failed checkout quote can retry the same cart safely', () async {
    final orders = _FailedQuoteOrders();
    final cartCubit = CartCubit(
      cartRepository: _RevisionCartRepository(),
      catalogRepository: const MockProductRepository(),
      branchId: 'branch-1',
      userIdProvider: () => 'test-user',
      serverWritesEnabled: false,
    );
    await cartCubit.settled;
    addTearDown(cartCubit.close);
    expect(cartCubit.serverRevision, 4);
    expect(cartCubit.state.items, hasLength(1));
    final cubit = _cubit(orders, branchId: 'branch-1', cartCubit: cartCubit);
    addTearDown(cubit.close);

    await cubit.refreshCheckoutQuote(cartCubit.state.items);

    expect(cubit.state.quoteError, 'failed');
    expect(
      cubit.state.quoteError,
      isNot(contains('private database quote details')),
    );

    // The checkout stream listener invokes the default path after emissions.
    // It must not resubmit the same failed revision automatically.
    await cubit.refreshCheckoutQuote(cartCubit.state.items);
    expect(orders.quoteCalls, 1);

    await cubit.refreshCheckoutQuote(cartCubit.state.items, forceRetry: true);

    expect(orders.quoteCalls, 2);
    expect(orders.expectedRevisions, [4, 4]);
    expect(cubit.state.quoteError, isNull);
    expect(cubit.state.checkoutQuote?.grandTotal, 25);
  });

  test('quote is refreshed when the server cart revision changes without new lines', () async {
    final orders = _FailedQuoteOrders();
    final cartCubit = CartCubit(
      cartRepository: _RevisionCartRepository(),
      catalogRepository: const MockProductRepository(),
      branchId: 'branch-1',
      userIdProvider: () => 'test-user',
      serverWritesEnabled: false,
    );
    await cartCubit.settled;
    addTearDown(cartCubit.close);
    final cubit = _cubit(orders, branchId: 'branch-1', cartCubit: cartCubit);
    addTearDown(cubit.close);
    final items = cartCubit.state.items;

    await cubit.refreshCheckoutQuote(items);
    await cubit.refreshCheckoutQuote(items, forceRetry: true);
    expect(cubit.hasCurrentQuote(items, requireAuthoritative: true), isTrue);

    cartCubit.acceptServerRevision(5);
    expect(cubit.hasCurrentQuote(items, requireAuthoritative: true), isFalse);
    await cubit.refreshCheckoutQuote(items);

    expect(orders.expectedRevisions, [4, 4, 5]);
    expect(cubit.hasCurrentQuote(items, requireAuthoritative: true), isTrue);
  });

  test(
    'moving a saved address with the same id invalidates its delivery quote',
    () async {
      const firstAddress = AddressModel(
        id: 'same-address',
        label: 'Home',
        details: 'First location',
        latitude: 24.7,
        longitude: 46.6,
      );
      const movedAddress = AddressModel(
        id: 'same-address',
        label: 'Home',
        details: 'Moved location',
        latitude: 24.8,
        longitude: 46.7,
      );
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        branchId: 'branch-1',
        zones: const [_zone],
      );
      addTearDown(cubit.close);
      await cubit.ensureLoaded();
      final items = [_line('p1')];
      cubit.selectAddress(firstAddress);
      await cubit.resolveZoneForSelectedAddress();
      expect(cubit.setFulfillment(FulfillmentType.delivery), isTrue);
      await cubit.refreshCheckoutQuote(items);
      expect(cubit.hasCurrentQuote(items), isTrue);

      cubit.selectAddress(movedAddress);

      expect(cubit.hasCurrentQuote(items), isFalse);
      await cubit.resolveZoneForSelectedAddress();
    },
  );

  test(
    'late quote for the previous fulfillment cannot replace the current quote',
    () async {
      final orders = _DeferredQuoteOrders();
      final cartCubit = CartCubit(
        cartRepository: _RevisionCartRepository(),
        catalogRepository: const MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => 'test-user',
        serverWritesEnabled: false,
      );
      await cartCubit.settled;
      addTearDown(cartCubit.close);
      final cubit = _cubit(
        orders,
        branchId: 'branch-1',
        zones: const [_zone],
        addresses: const [_address],
        cartCubit: cartCubit,
      );
      addTearDown(cubit.close);
      await cubit.load();
      final items = cartCubit.state.items;

      final pickupQuote = cubit.refreshCheckoutQuote(items);
      await Future<void>.delayed(Duration.zero);
      expect(orders.pending, hasLength(1));
      cubit.setFulfillment(FulfillmentType.delivery);
      final deliveryQuote = cubit.refreshCheckoutQuote(items);
      await Future<void>.delayed(Duration.zero);
      expect(orders.pending, hasLength(2));

      orders.pending[1].complete(
        CheckoutQuote(
          subtotal: 25,
          discountTotal: 0,
          deliveryFee: 25,
          taxTotal: 0,
          grandTotal: 50,
          currencyCode: 'SAR',
          cartRevision: 4,
        ),
      );
      await deliveryQuote;
      orders.pending[0].complete(
        CheckoutQuote(
          subtotal: 25,
          discountTotal: 0,
          deliveryFee: 0,
          taxTotal: 0,
          grandTotal: 25,
          currencyCode: 'SAR',
          cartRevision: 4,
        ),
      );
      await pickupQuote;

      expect(cubit.state.fulfillment, FulfillmentType.delivery);
      expect(cubit.state.checkoutQuote?.deliveryFee, 25);
      expect(cubit.state.checkoutQuote?.grandTotal, 50);
    },
  );

  test(
    'coupon approval is rejected if its cart revision changed in flight',
    () async {
      final cartCubit = CartCubit(
        cartRepository: _RevisionCartRepository(),
        catalogRepository: const MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => 'test-user',
        serverWritesEnabled: false,
      );
      await cartCubit.settled;
      addTearDown(cartCubit.close);
      final coupons = _DeferredCoupons();
      final cubit = _cubit(
        _FakeOrders(),
        branchId: 'branch-1',
        cartCubit: cartCubit,
        coupons: coupons,
      );
      addTearDown(cubit.close);
      final validation = cubit.applyCoupon(
        'SAVE',
        items: cartCubit.state.items,
      );
      await Future<void>.delayed(Duration.zero);
      cartCubit.acceptServerRevision(5);
      coupons.pending.single.complete(
        ValidatedCoupon(
          coupon: CouponModel(id: 'coupon-save', code: 'SAVE'),
          discount: 5,
          subtotal: 25,
          cartRevision: 4,
        ),
      );
      expect(await validation, isFalse);
      expect(cubit.state.appliedCoupon, isNull);
      expect(cubit.state.isApplyingCoupon, isFalse);
      expect(cartCubit.serverRevision, 5);
    },
  );

  test('authoritative quote removes a coupon it no longer discounts', () async {
    final orders = _FailedQuoteOrders(failFirstQuote: false);
    final cartCubit = CartCubit(
      cartRepository: _RevisionCartRepository(),
      catalogRepository: const MockProductRepository(),
      branchId: 'branch-1',
      userIdProvider: () => 'test-user',
      serverWritesEnabled: false,
    );
    await cartCubit.settled;
    addTearDown(cartCubit.close);
    final coupons = _FakeCoupons(
      result: (code, subtotal) => ValidatedCoupon(
        coupon: CouponModel(id: 'coupon-$code', code: code),
        discount: 5,
        subtotal: subtotal,
        cartRevision: 4,
      ),
    );
    final cubit = _cubit(
      orders,
      branchId: 'branch-1',
      cartCubit: cartCubit,
      coupons: coupons,
    );
    addTearDown(cubit.close);
    await cubit.load();

    expect(
      await cubit.applyCoupon('SAVE', items: cartCubit.state.items),
      isTrue,
    );
    await cubit.refreshCheckoutQuote(cartCubit.state.items);

    expect(cubit.state.appliedCoupon, isNull);
    expect(cubit.state.couponErrorCopy, S.couponNotAppliedAtCheckout);
    expect(cubit.state.checkoutQuote, isNull);
    await cubit.refreshCheckoutQuote(cartCubit.state.items);
    expect(orders.quoteCouponCodes, ['SAVE', null]);
    expect(
      cubit.hasCurrentQuote(cartCubit.state.items, requireAuthoritative: true),
      isTrue,
    );
  });

  test(
    'delivery minimum rejection has a clear message and is not retryable',
    () async {
      final orders = _FailedQuoteOrders(
        firstQuoteError: PostgrestException(
          message: 'order total below delivery minimum',
          code: '23514',
        ),
      );
      final cartCubit = CartCubit(
        cartRepository: _RevisionCartRepository(),
        catalogRepository: const MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => 'test-user',
        serverWritesEnabled: false,
      );
      await cartCubit.settled;
      addTearDown(cartCubit.close);
      final cubit = _cubit(
        orders,
        branchId: 'branch-1',
        cartCubit: cartCubit,
        addresses: const [_address],
        zones: const [
          DeliveryZone(
            id: 'zone-minimum',
            nameAr: 'منطقة',
            nameEn: 'Zone',
            deliveryFee: 5,
            minOrderAmount: 50,
          ),
        ],
      );
      addTearDown(cubit.close);
      await cubit.load();
      cubit.selectDeliveryZone(cubit.state.deliveryZones.single);

      await cubit.refreshCheckoutQuote(cartCubit.state.items);

      expect(orders.quoteCalls, 1);
      expect(cubit.state.quoteError, 'failed');
      expect(cubit.state.quoteErrorReason, AppCopy.deliveryMinimumNotMet);
      expect(cubit.state.quoteErrorCopy, S.deliveryMinimumNotMet);
      expect(cubit.state.checkoutQuote, isNull);
      expect(cubit.state.quoteLoading, isFalse);

      // Re-entering/rebuilding with the same quote inputs cannot turn the
      // business rejection into an automatic Retry loop.
      await cubit.refreshCheckoutQuote(cartCubit.state.items);
      expect(orders.quoteCalls, 1);
      await cubit.refreshCheckoutQuote(cartCubit.state.items, forceRetry: true);
      expect(orders.quoteCalls, 1);
    },
  );

  test(
    'contact phone policy error is actionable and does not quote loop',
    () async {
      final orders = _FailedQuoteOrders(
        firstQuoteError: PostgrestException(
          message: 'valid contact phone required',
          code: '42501',
        ),
      );
      final cartCubit = CartCubit(
        cartRepository: _RevisionCartRepository(),
        catalogRepository: const MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => 'test-user',
        serverWritesEnabled: false,
      );
      await cartCubit.settled;
      addTearDown(cartCubit.close);
      final cubit = _cubit(orders, branchId: 'branch-1', cartCubit: cartCubit);
      addTearDown(cubit.close);
      await cubit.load();

      await cubit.refreshCheckoutQuote(cartCubit.state.items);
      expect(
        cubit.state.quoteErrorReason,
        AppCopy.checkoutContactPhoneRequired,
      );
      expect(cubit.state.quoteErrorCopy, S.checkoutContactPhoneRequired);
      expect(orders.quoteCalls, 1);

      await cubit.refreshCheckoutQuote(cartCubit.state.items);
      expect(orders.quoteCalls, 1);

      // Explicit retry runs after the contact profile has been saved.
      await cubit.refreshCheckoutQuote(cartCubit.state.items, forceRetry: true);
      expect(orders.quoteCalls, 2);
    },
  );

  test(
    'a failed cart sync is not retried on every checkout state emission',
    () async {
      final cartCubit = _FailingCartSyncCubit();
      addTearDown(cartCubit.close);
      await cartCubit.settled;
      final cubit = _cubit(
        _FakeOrders(),
        branchId: 'branch-1',
        cartCubit: cartCubit,
      );
      addTearDown(cubit.close);

      await cubit.refreshCheckoutQuote(cartCubit.state.items);
      expect(cartCubit.flushCalls, 1);
      expect(cubit.state.quoteError, 'failed');

      // The checkout/cart listeners can both emit after failure. Their default
      // refresh path must stop before trying the stale sync again.
      await cubit.refreshCheckoutQuote(cartCubit.state.items);
      expect(cartCubit.flushCalls, 1);

      // A shopper's explicit retry still makes exactly one new attempt.
      await cubit.refreshCheckoutQuote(cartCubit.state.items, forceRetry: true);
      expect(cartCubit.flushCalls, 2);
    },
  );
  // ---------- Per-line discount breakdown ----------

  test('applying a coupon fetches the per-line breakdown', () async {
    final orders = _FakeOrders(result: _placed());
    final coupons = _FakeCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 6, subtotal: subtotal),
      // _line builds a 25.00 line; quantity 2 is the eligible one.
      breakdown: const [
        CouponLineDiscount(
          productId: 'p1',
          nameEn: 'Latte',
          lineTotal: 50,
          discount: 6,
        ),
        CouponLineDiscount(
          productId: 'p2',
          nameEn: 'Cookie',
          lineTotal: 25,
          discount: 0,
          isEligible: false,
        ),
      ],
    );
    final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
    await cubit.load();

    final applied = await cubit.applyCoupon(
      'COLD',
      items: [_line('p1', quantity: 2), _line('p2')],
    );
    await Future<void>.delayed(Duration.zero);

    expect(applied, isTrue);
    final state = cubit.state.appliedCoupon!;
    expect(state.lines, hasLength(2));
    // The explanation never changes the money.
    expect(state.discount, 6);
    expect(cubit.summary(75).discount, 6);
    expect(cubit.summary(75).total, 69);
    expect(state.discountedLines.single.productId, 'p1');
    expect(state.isPartial, isTrue);
    await cubit.close();
  });

  test('a missing breakdown still applies the discount', () async {
    // An older deployment has no breakdown RPC. The total is already approved
    // and correct, so losing the explanation must not lose the discount.
    final orders = _FakeOrders(result: _placed());
    final coupons = _FakeCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 6.25, subtotal: subtotal),
    );
    final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
    await cubit.load();

    final applied = await cubit.applyCoupon('SAVE25', items: [_line('p1')]);

    expect(applied, isTrue);
    expect(cubit.state.appliedCoupon!.discount, 6.25);
    expect(cubit.state.appliedCoupon!.lines, isEmpty);
    // _line is a 25.00 line, and the approval is priced for exactly that cart.
    expect(cubit.summary(25).discount, 6.25);
    await cubit.close();
  });

  test('removing the coupon drops the breakdown with it', () async {
    final orders = _FakeOrders(result: _placed());
    final coupons = _FakeCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 2.4, subtotal: subtotal),
      breakdown: const [
        CouponLineDiscount(productId: 'p1', lineTotal: 12, discount: 2.4),
      ],
    );
    final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
    await cubit.load();
    await cubit.applyCoupon('COLD', items: [_line('p1')]);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.appliedCoupon!.lines, isNotEmpty);

    cubit.removeCoupon();

    expect(cubit.state.appliedCoupon, isNull);
    // The approval only ever applied to the cart it was priced for.
    expect(cubit.summary(25).discount, 0);
    await cubit.close();
  });

  test('a successful setDefault updates the default flag without changing the list', () async {
    final addresses = [
      AddressModel(id: 'a1', label: 'Home', details: 'Street 1'),
      AddressModel(id: 'a2', label: 'Work', details: 'Street 2'),
    ];
    final repository = _FakeAddresses(addresses);
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(orders, addressesRepository: repository);
    await cubit.load();

    await cubit.setDefaultAddress('a2');

    expect(repository.setDefaultCalls, 1);
    expect(cubit.state.addresses, hasLength(2));
    expect(
      cubit.state.addresses.firstWhere((a) => a.id == 'a2').isDefault,
      isTrue,
    );
    expect(
      cubit.state.addresses.firstWhere((a) => a.id == 'a1').isDefault,
      isFalse,
    );
    expect(cubit.state.error, isNull);
  });

  test(
    'a failed setDefault reports the error and keeps the previous default',
    () async {
      final addresses = [
        AddressModel(
          id: 'a1',
          label: 'Home',
          details: 'Street 1',
          isDefault: true,
        ),
        AddressModel(id: 'a2', label: 'Work', details: 'Street 2'),
      ];
      final repository = _FakeAddresses(addresses)
        ..setDefaultError = StateError('boom');
      final orders = _FakeOrders(result: _placed());
      final cubit = _cubit(orders, addressesRepository: repository);
      await cubit.load();

      await cubit.setDefaultAddress('a2');

      expect(repository.setDefaultCalls, 1);
      // The repository failure must not be swallowed.
      expect(cubit.state.error, isNotNull);
      // The address list is preserved unchanged.
      expect(cubit.state.addresses, hasLength(2));
      expect(
        cubit.state.addresses.firstWhere((a) => a.id == 'a1').isDefault,
        isTrue,
        reason: 'a failed default change must not flip the local flag',
      );
      expect(
        cubit.state.addresses.firstWhere((a) => a.id == 'a2').isDefault,
        isFalse,
      );
    },
  );

  test(
    'a successful placement maps every line and shows the server totals',
    () async {
      final orders = _FakeOrders(result: _placed());
      final cubit = _cubit(orders, branchId: 'branch-1');
      await cubit.load();

      final placed = await cubit.placeOrder(
        items: [
          CartItem(
            product: _product('p1'),
            quantity: 2,
            note: 'Large',
            optionValueIds: const ['a'],
            bundleId: 'bundle-1',
          ),
        ],
      );

      expect(placed, isTrue);
      expect(cubit.state.isPlacingOrder, isFalse);
      expect(cubit.state.orderError, isNull);
      expect(cubit.state.lastOrder, isNotNull);
      // The receipt shows what the server persisted, not the device total.
      expect(cubit.state.lastOrder!.total, 40);
      expect(cubit.state.lastOrder!.id, 'ORD-1');

      expect(orders.branchId, 'branch-1');
      expect(orders.fulfillmentType, 'pickup');
      expect(orders.deliveryZoneId, isNull);
      expect(orders.addressId, isNull);
      expect(orders.lines, hasLength(1));
      final line = orders.lines!.single;
      expect(line.productId, 'p1');
      expect(line.quantity, 2);
      expect(line.note, 'Large');
      expect(line.optionValueIds, const ['a']);
      expect(line.bundleId, 'bundle-1');

      await cubit.close();
    },
  );

  test(
    'a failed placement reports the error and never fabricates a receipt',
    () async {
      final orders = _FakeOrders(error: StateError('boom'));
      final cubit = _cubit(orders, branchId: 'branch-1');
      await cubit.load();

      final ok = await cubit.placeOrder(
        items: [CartItem(product: _product('p1'))],
      );

      expect(ok, isFalse);
      expect(cubit.state.isPlacingOrder, isFalse);
      expect(cubit.state.lastOrder, isNull);
      expect(cubit.state.orderErrorCopy, S.orderFailed);

      await cubit.close();
    },
  );

  test(
    'a timed-out placement releases loading and retries the same order key',
    () async {
      final orders = _FakeOrders(result: _placed())
        ..pendingPlace = Completer<PlacedOrder>();
      final cubit = _cubit(
        orders,
        branchId: 'branch-1',
        requestTimeout: const Duration(milliseconds: 5),
      );
      await cubit.load();

      expect(await cubit.placeOrder(items: [_line('p1')]), isFalse);
      final firstKey = orders.idempotencyKeys.single;
      expect(cubit.state.isPlacingOrder, isFalse);
      expect(cubit.state.orderErrorCopy, S.checkoutRequestTimedOut);

      // The first request may have reached the server after the client timed
      // out. A retry with the unchanged cart must replay that exact attempt.
      orders.pendingPlace!.complete(_placed());
      expect(await cubit.placeOrder(items: [_line('p1')]), isTrue);
      expect(orders.idempotencyKeys, [firstKey, firstKey]);

      await cubit.close();
    },
  );

  test(
    'verified phone rejection is explained without weakening checkout',
    () async {
      final orders = _FakeOrders(error: StateError('verified phone required'));
      final cubit = _cubit(orders, branchId: 'branch-1');
      await cubit.load();

      final placed = await cubit.placeOrder(
        items: [CartItem(product: _product('p1'))],
      );

      expect(placed, isFalse);
      expect(cubit.state.orderErrorCopy, S.checkoutPhoneUnverified);
      expect(cubit.state.lastOrder, isNull);
      await cubit.close();
    },
  );

  test('a missing branch is rejected before any server call', () async {
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(orders);
    await cubit.load();

    final ok = await cubit.placeOrder(
      items: [CartItem(product: _product('p1'))],
    );

    expect(ok, isFalse);
    expect(cubit.state.orderError, isNotNull);
    expect(orders.lines, isNull);

    await cubit.close();
  });

  test('an empty cart is rejected before any server call', () async {
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(orders, branchId: 'branch-1');
    await cubit.load();

    final ok = await cubit.placeOrder(items: const []);

    expect(ok, isFalse);
    expect(cubit.state.orderError, isNotNull);
    expect(orders.lines, isNull);

    await cubit.close();
  });

  test(
    'delivery passes the selected zone and address and prices the zone fee',
    () async {
      final orders = _FakeOrders(result: _placed(deliveryFee: 25));
      final cubit = _cubit(
        orders,
        branchId: 'branch-1',
        zones: const [_zone],
        addresses: const [_address],
      );
      await cubit.load();

      expect(cubit.state.deliveryZones, hasLength(1));
      expect(cubit.state.fulfillment, FulfillmentType.pickup);
      expect(cubit.summary(40).deliveryFee, 0);

      cubit.setFulfillment(FulfillmentType.delivery);
      expect(cubit.state.fulfillment, FulfillmentType.delivery);
      expect(cubit.state.selectedDeliveryZone?.id, 'zone-1');
      // Delivery fee is the zone's own fee, never the pickup default.
      expect(cubit.summary(40).deliveryFee, 25);

      final placed = await cubit.placeOrder(
        items: [CartItem(product: _product('p1'))],
      );

      expect(placed, isTrue);
      expect(orders.fulfillmentType, 'delivery');
      expect(orders.deliveryZoneId, 'zone-1');
      expect(orders.addressId, 'addr-1');

      await cubit.close();
    },
  );

  test('delivery is refused when the branch serves no zones', () async {
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(orders, branchId: 'branch-1');
    await cubit.load();

    final applied = cubit.setFulfillment(FulfillmentType.delivery);

    expect(applied, isFalse);
    expect(cubit.state.fulfillment, FulfillmentType.pickup);
    expect(cubit.state.orderErrorCopy, S.deliveryUnavailable);
    expect(cubit.state.deliveryBlocked, isTrue);

    await cubit.close();
  });

  test(
    'a missing delivery-zones bridge is a load failure, not "no zones"',
    () async {
      final orders = _FakeOrders(result: _placed());
      final cubit = _cubit(
        orders,
        branchId: 'branch-1',
        deliveryZones: _ThrowingDeliveryZones(
          DeliveryZonesFailure.bridgeMissing,
        ),
      );
      await cubit.load();

      expect(cubit.state.deliveryZones, isEmpty);
      expect(cubit.state.deliveryZonesLoadFailed, isTrue);
      expect(cubit.state.fulfillment, FulfillmentType.pickup);

      await cubit.close();
    },
  );

  test('a network or permission error is reported as a load failure', () async {
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(
      orders,
      branchId: 'branch-1',
      deliveryZones: _ThrowingDeliveryZones(DeliveryZonesFailure.backendError),
    );
    await cubit.load();

    expect(cubit.state.deliveryZonesLoadFailed, isTrue);
    expect(cubit.state.fulfillment, FulfillmentType.pickup);

    await cubit.close();
  });

  test(
    'a failed zone load refuses delivery with the load-failure message',
    () async {
      final orders = _FakeOrders(result: _placed());
      final cubit = _cubit(
        orders,
        branchId: 'branch-1',
        deliveryZones: _ThrowingDeliveryZones(
          DeliveryZonesFailure.bridgeMissing,
        ),
      );
      await cubit.load();

      final applied = cubit.setFulfillment(FulfillmentType.delivery);

      expect(applied, isFalse);
      expect(cubit.state.fulfillment, FulfillmentType.pickup);
      expect(cubit.state.orderErrorCopy, S.deliveryUnavailableError);
      expect(cubit.state.deliveryBlocked, isTrue);

      await cubit.close();
    },
  );

  test(
    'a blocked delivery request cannot be silently placed as pickup',
    () async {
      final orders = _FakeOrders(result: _placed());
      final cubit = _cubit(orders, branchId: 'branch-1');
      await cubit.load();

      cubit.setFulfillment(FulfillmentType.delivery);
      final ok = await cubit.placeOrder(
        items: [CartItem(product: _product('p1'))],
      );

      expect(ok, isFalse);
      expect(cubit.state.orderErrorCopy, S.deliveryChoosePickup);
      expect(orders.lines, isNull); // the server is never called

      await cubit.close();
    },
  );

  test(
    'checkout proceeds after the shopper explicitly chooses pickup',
    () async {
      final orders = _FakeOrders(result: _placed());
      final cubit = _cubit(orders, branchId: 'branch-1');
      await cubit.load();

      cubit.setFulfillment(FulfillmentType.delivery);
      expect(cubit.state.deliveryBlocked, isTrue);

      cubit.setFulfillment(FulfillmentType.pickup);
      expect(cubit.state.deliveryBlocked, isFalse);
      expect(cubit.state.orderError, isNull);

      final ok = await cubit.placeOrder(
        items: [CartItem(product: _product('p1'))],
      );

      expect(ok, isTrue);
      expect(orders.fulfillmentType, 'pickup');

      await cubit.close();
    },
  );

  test(
    'delivery without a saved address is rejected before any server call',
    () async {
      final orders = _FakeOrders(result: _placed(deliveryFee: 25));
      final cubit = _cubit(orders, branchId: 'branch-1', zones: const [_zone]);
      await cubit.load();

      cubit.setFulfillment(FulfillmentType.delivery);
      final ok = await cubit.placeOrder(
        items: [CartItem(product: _product('p1'))],
      );

      expect(ok, isFalse);
      expect(cubit.state.orderError, isNotNull);
      expect(orders.lines, isNull);

      await cubit.close();
    },
  );

  // ---------- F3: server-approved coupon, tied to one cart ----------

  test(
    'a product-scoped coupon shows the server discount, not a recompute',
    () async {
      final orders = _FakeOrders(result: _placed());
      final coupons = _FakeCoupons(
        result: (code, subtotal) =>
            _validated(code, discount: 6.25, subtotal: subtotal),
      );
      final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
      await cubit.load();

      // p1 eligible, p2 ineligible; 25% of the whole 50 would be 12.5.
      final items = [_line('p1'), _line('p2')];
      final applied = await cubit.applyCoupon('SAVE25', items: items);

      expect(applied, isTrue);
      expect(cubit.state.appliedCoupon!.discount, 6.25);
      expect(cubit.summary(50).discount, 6.25);
      expect(cubit.summary(50).total, 43.75);
      expect(cubit.summary(50).discount, isNot(12.5));
      // Cart replacement and scoped validation now share one server RPC.
      expect(coupons.cartValidationCalls, 1);
      expect(coupons.validatedCartLines, hasLength(2));
      expect(orders.syncCount, 0);

      await cubit.close();
    },
  );

  test('a coupon is dropped when the eligible line is removed', () async {
    final orders = _FakeOrders(result: _placed());
    final coupons = _FakeCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 6.25, subtotal: subtotal),
    );
    final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
    await cubit.load();

    await cubit.applyCoupon('SAVE25', items: [_line('p1'), _line('p2')]);
    expect(cubit.state.appliedCoupon, isNotNull);

    cubit.onCartChanged([_line('p2')]);

    expect(cubit.state.appliedCoupon, isNull);
    expect(cubit.summary(25).discount, 0);

    await cubit.close();
  });

  test(
    'a coupon is dropped when a quantity changes after validation',
    () async {
      final orders = _FakeOrders(result: _placed());
      final coupons = _FakeCoupons(
        result: (code, subtotal) =>
            _validated(code, discount: 5, subtotal: subtotal),
      );
      final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
      await cubit.load();

      await cubit.applyCoupon('SAVE', items: [_line('p1')]);
      expect(cubit.state.appliedCoupon, isNotNull);

      cubit.onCartChanged([_line('p1', quantity: 2)]);

      expect(cubit.state.appliedCoupon, isNull);

      await cubit.close();
    },
  );

  test('a coupon is dropped when an ineligible line is added', () async {
    final orders = _FakeOrders(result: _placed());
    final coupons = _FakeCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 5, subtotal: subtotal),
    );
    final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
    await cubit.load();

    await cubit.applyCoupon('SAVE', items: [_line('p1')]);
    expect(cubit.state.appliedCoupon, isNotNull);

    cubit.onCartChanged([_line('p1'), _line('p3')]);

    expect(cubit.state.appliedCoupon, isNull);

    await cubit.close();
  });

  test(
    'removing a coupon cancels a validation response already in flight',
    () async {
      final coupons = _DeferredCoupons();
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        branchId: 'branch-1',
        coupons: coupons,
      );
      await cubit.load();

      final apply = cubit.applyCoupon('SAVE', items: [_line('p1')]);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.isApplyingCoupon, isTrue);

      cubit.removeCoupon();
      coupons.pending.single.complete(
        _validated('SAVE', discount: 5, subtotal: 25),
      );

      expect(await apply, isFalse);
      expect(cubit.state.appliedCoupon, isNull);
      expect(cubit.state.isApplyingCoupon, isFalse);
      await cubit.close();
    },
  );

  test('coupon breakdown failure does not undo server approval', () async {
    final coupons = _FakeCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 5, subtotal: subtotal),
      breakdownError: StateError('optional line breakdown unavailable'),
    );
    final cubit = _cubit(
      _FakeOrders(result: _placed()),
      branchId: 'branch-1',
      coupons: coupons,
    );
    await cubit.load();

    final applied = await cubit.applyCoupon('SAVE', items: [_line('p1')]);

    expect(applied, isTrue);
    expect(cubit.state.appliedCoupon?.discount, 5);
    expect(cubit.state.couponError, isNull);
    expect(cubit.state.isApplyingCoupon, isFalse);
    await cubit.close();
  });

  test('approved coupon does not wait for an optional breakdown and ignores it after removal', () async {
    final coupons = _DeferredBreakdownCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 5, subtotal: subtotal),
    );
    final cubit = _cubit(
      _FakeOrders(result: _placed()),
      branchId: 'branch-1',
      coupons: coupons,
    );
    addTearDown(cubit.close);
    await cubit.load();

    expect(await cubit.applyCoupon('SAVE', items: [_line('p1')]), isTrue);
    expect(cubit.state.appliedCoupon?.discount, 5);
    expect(cubit.state.isApplyingCoupon, isFalse);

    cubit.removeCoupon();
    coupons.pendingBreakdown.complete(const []);
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.appliedCoupon, isNull);
  });

  test('a coupon is dropped when a line options change', () async {
    final orders = _FakeOrders(result: _placed());
    final coupons = _FakeCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 5, subtotal: subtotal),
    );
    final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
    await cubit.load();

    await cubit.applyCoupon('SAVE', items: [_line('p1')]);
    expect(cubit.state.appliedCoupon, isNotNull);

    cubit.onCartChanged([
      _line('p1', options: const ['opt-large']),
    ]);

    expect(cubit.state.appliedCoupon, isNull);

    await cubit.close();
  });

  test('a coupon is dropped on a branch change', () async {
    final orders = _FakeOrders(result: _placed());
    final coupons = _FakeCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 5, subtotal: subtotal),
    );
    final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
    await cubit.load();

    await cubit.applyCoupon('SAVE', items: [_line('p1')]);
    expect(cubit.state.appliedCoupon, isNotNull);

    cubit.setBranch('branch-2');

    expect(cubit.state.appliedCoupon, isNull);

    await cubit.close();
  });

  test('late delivery zones from the previous branch are discarded', () async {
    final orders = _FakeOrders(result: _placed());
    final zones = _DeferredDeliveryZones();
    final cubit = _cubit(orders, branchId: 'branch-1', deliveryZones: zones);
    await zones.waitForRequest('branch-1');

    cubit.setBranch('branch-2');
    await zones.waitForRequest('branch-2');
    final branchTwoZone = const DeliveryZone(
      id: 'zone-branch-2',
      nameAr: 'منطقة ٢',
      nameEn: 'Branch 2 zone',
      deliveryFee: 10,
    );
    final branchTwoState = cubit.stream.firstWhere(
      (state) => state.deliveryZones.singleOrNull?.id == branchTwoZone.id,
    );
    for (final request in zones.pending['branch-2']!) {
      request.complete([branchTwoZone]);
    }
    await branchTwoState;

    final branchOneRequests = zones.pending['branch-1']!;
    for (final request in branchOneRequests) {
      request.complete([_zone]);
    }
    await Future.wait(branchOneRequests.map((request) => request.future));

    expect(cubit.state.deliveryZones.single.id, branchTwoZone.id);
    expect(cubit.state.selectedDeliveryZone?.id, branchTwoZone.id);
    await cubit.close();
  });

  test(
    'late address-zone response cannot replace the newest address result',
    () async {
      const firstAddress = AddressModel(
        id: 'addr-1',
        label: 'Home',
        details: 'First',
        latitude: 24.7,
        longitude: 46.6,
      );
      const secondAddress = AddressModel(
        id: 'addr-1',
        label: 'Home',
        details: 'Moved',
        latitude: 24.8,
        longitude: 46.7,
      );
      const secondZone = DeliveryZone(
        id: 'zone-new-address',
        nameAr: 'منطقة جديدة',
        nameEn: 'New address zone',
        deliveryFee: 12,
      );
      final zones = _DeferredPointDeliveryZones(const [_zone]);
      final cubit = _cubit(
        _FakeOrders(result: _placed()),
        branchId: 'branch-1',
        deliveryZones: zones,
        deferInitialLoad: true,
      );
      addTearDown(cubit.close);
      await cubit.load();

      cubit.selectAddress(firstAddress);
      await Future<void>.delayed(Duration.zero);
      cubit.selectAddress(secondAddress);
      await Future<void>.delayed(Duration.zero);
      expect(zones.pendingPoints, hasLength(2));

      zones.pendingPoints[1].complete([secondZone]);
      await Future<void>.delayed(Duration.zero);
      zones.pendingPoints[0].complete(const []);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.selectedDeliveryZone?.id, secondZone.id);
      expect(cubit.state.addressOutOfZone, isFalse);
      expect(cubit.state.isResolvingZone, isFalse);
    },
  );

  test(
    'a newer coupon validation supersedes a slower earlier response',
    () async {
      final orders = _FakeOrders(result: _placed());
      final coupons = _DeferredCoupons();
      final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
      await cubit.load();

      final items = [_line('p1')];
      final first = cubit.applyCoupon('FIRST', items: items);
      await Future<void>.delayed(Duration.zero);
      expect(coupons.pending, hasLength(1));

      // A later coupon intent wins even though the first server call is slower.
      final second = cubit.applyCoupon('SECOND', items: items);
      await Future<void>.delayed(Duration.zero);
      expect(coupons.pending, hasLength(2));

      coupons.pending[1].complete(
        _validated('SECOND', discount: 4, subtotal: 25),
      );
      expect(await second, isTrue);
      coupons.pending[0].complete(
        _validated('FIRST', discount: 9, subtotal: 25),
      );
      expect(await first, isFalse);

      expect(cubit.state.appliedCoupon!.coupon.code, 'SECOND');
      expect(cubit.summary(25).discount, 4);

      await cubit.close();
    },
  );

  test('a failed cart sync leaves no coupon applied', () async {
    final orders = _FakeOrders(
      result: _placed(),
      syncError: StateError('offline'),
    );
    final coupons = _FakeCoupons(
      result: (code, subtotal) =>
          _validated(code, discount: 5, subtotal: subtotal),
      syncError: StateError('offline'),
    );
    final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
    await cubit.load();

    final applied = await cubit.applyCoupon('SAVE', items: [_line('p1')]);

    expect(applied, isFalse);
    expect(cubit.state.appliedCoupon, isNull);
    expect(cubit.state.couponErrorCopy, S.couponCheckFailed);
    expect(cubit.summary(25).discount, 0);

    await cubit.close();
  });

  test(
    'rejecting a reused coupon and clearing its text keep payment quote ready',
    () async {
      final cart = CartCubit(
        cartRepository: _RevisionCartRepository(),
        catalogRepository: const MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => 'test-user',
        serverWritesEnabled: false,
      );
      addTearDown(cart.close);
      await cart.settled;
      final orders = _FailedQuoteOrders(failFirstQuote: false);
      final checkout = _cubit(
        orders,
        branchId: 'branch-1',
        cartCubit: cart,
        deferInitialLoad: true,
        coupons: _FakeCoupons(
          error: const CouponRejectedException(reasonCode: 'per_user_limit'),
        ),
      );
      addTearDown(checkout.close);
      await checkout.refreshCheckoutQuote(cart.state.items);
      final quote = checkout.state.checkoutQuote;
      expect(
        checkout.hasCurrentQuote(cart.state.items, requireAuthoritative: true),
        isTrue,
      );
      expect(
        await checkout.applyCoupon('USED', items: cart.state.items),
        isFalse,
      );
      expect(checkout.state.couponRejection?.reasonCode, 'per_user_limit');
      expect(checkout.state.isApplyingCoupon, isFalse);
      expect(
        checkout.hasCurrentQuote(cart.state.items, requireAuthoritative: true),
        isTrue,
      );
      checkout.removeCoupon(); // The clear icon on a rejected input.
      expect(identical(checkout.state.checkoutQuote, quote), isTrue);
      expect(
        checkout.hasCurrentQuote(cart.state.items, requireAuthoritative: true),
        isTrue,
      );
      expect(orders.quoteCalls, 1);
    },
  );

  test('a rejected validation leaves no coupon applied', () async {
    final orders = _FakeOrders(result: _placed());
    final coupons = _FakeCoupons(
      error: const CouponRejectedException(
        legacyMessage: 'code does not apply to your items',
      ),
    );
    final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
    await cubit.load();

    final applied = await cubit.applyCoupon('NOPE', items: [_line('p1')]);

    expect(applied, isFalse);
    expect(cubit.state.appliedCoupon, isNull);
    // A legacy message with no reason code is translated rather than echoed,
    // so the customer is not handed provider English on an Arabic screen.
    expect(
      cubit.state.couponErrorCopy,
      S.couponRejected('code does not apply to your items'),
    );

    await cubit.close();
  });

  test(
    'the server re-validates the coupon at placement and prices the order',
    () async {
      final orders = _FakeOrders(result: _placed());
      final coupons = _FakeCoupons(
        result: (code, subtotal) =>
            _validated(code, discount: 5, subtotal: subtotal),
      );
      final cubit = _cubit(orders, branchId: 'branch-1', coupons: coupons);
      await cubit.load();

      await cubit.applyCoupon('SAVE', items: [_line('p1')]);
      final ok = await cubit.placeOrder(items: [_line('p1')]);

      expect(ok, isTrue);
      expect(coupons.cartValidationCalls, 1);
      expect(coupons.validatedCartLines, hasLength(1));
      expect(orders.syncCount, 0);
      // The code travels; the server re-prices it and the receipt is its total.
      expect(orders.couponCode, 'SAVE');
      expect(cubit.state.lastOrder!.total, 40);

      await cubit.close();
    },
  );

  test(
    'a retry after an ambiguous response reuses its idempotency key',
    () async {
      final orders = _FakeOrders(result: _placed(), failFirstAfterCommit: true);
      final cubit = _cubit(orders, branchId: 'branch-1');
      await cubit.load();

      expect(await cubit.placeOrder(items: [_line('p1')]), isFalse);
      final firstKey = orders.idempotencyKeys.single;
      expect(await cubit.placeOrder(items: [_line('p1')]), isTrue);

      expect(orders.idempotencyKeys, [firstKey, firstKey]);
      await cubit.close();
    },
  );

  test(
    'an ambiguous order retry after checkout recreation reuses its key',
    () async {
      SharedPreferences.setMockInitialValues({});
      const userId = 'user-persisted';
      final firstOrders = _FakeOrders(
        result: _placed(),
        failFirstAfterCommit: true,
      );
      final firstCubit = _cubit(
        firstOrders,
        branchId: 'branch-1',
        currentUserIdProvider: () => userId,
      );
      await firstCubit.load();
      expect(await firstCubit.placeOrder(items: [_line('p1')]), isFalse);
      final firstKey = firstOrders.idempotencyKeys.single;
      await firstCubit.close();

      final retryOrders = _FakeOrders(result: _placed());
      final retryCubit = _cubit(
        retryOrders,
        branchId: 'branch-1',
        currentUserIdProvider: () => userId,
      );
      await retryCubit.load();
      expect(await retryCubit.placeOrder(items: [_line('p1')]), isTrue);

      expect(retryOrders.idempotencyKeys.single, firstKey);
      await retryCubit.close();
    },
  );

  test('a purchase without a settled attempt reuses its key', () async {
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(orders, branchId: 'branch-1');
    await cubit.load();

    expect(await cubit.placeOrder(items: [_line('p1')]), isTrue);
    final firstKey = orders.idempotencyKeys.single;
    // The order row exists but the attempt is not over yet - the customer has
    // not paid. Retapping must hit the same order, not a second unpaid one.
    expect(await cubit.placeOrder(items: [_line('p1')]), isTrue);

    expect(orders.idempotencyKeys, [firstKey, firstKey]);
    await cubit.close();
  });

  test('a settled attempt gives the next purchase a different key', () async {
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(orders, branchId: 'branch-1');
    await cubit.load();

    expect(await cubit.placeOrder(items: [_line('p1')]), isTrue);
    final firstKey = orders.idempotencyKeys.single;
    await cubit.settleOrderAttempt();
    expect(await cubit.placeOrder(items: [_line('p1')]), isTrue);

    expect(orders.idempotencyKeys, hasLength(2));
    expect(orders.idempotencyKeys[1], isNot(firstKey));
    await cubit.close();
  });

  test(
    'a settled attempt clears the stored key for the next session',
    () async {
      SharedPreferences.setMockInitialValues({});
      const userId = 'user-settled';
      final firstOrders = _FakeOrders(result: _placed());
      final firstCubit = _cubit(
        firstOrders,
        branchId: 'branch-1',
        currentUserIdProvider: () => userId,
      );
      await firstCubit.load();
      expect(await firstCubit.placeOrder(items: [_line('p1')]), isTrue);
      await firstCubit.settleOrderAttempt();
      await firstCubit.close();

      final nextOrders = _FakeOrders(result: _placed());
      final nextCubit = _cubit(
        nextOrders,
        branchId: 'branch-1',
        currentUserIdProvider: () => userId,
      );
      await nextCubit.load();
      expect(await nextCubit.placeOrder(items: [_line('p1')]), isTrue);

      expect(
        nextOrders.idempotencyKeys.single,
        isNot(firstOrders.idempotencyKeys.single),
      );
      await nextCubit.close();
    },
  );

  test('a changed order after a failed attempt gets a new key', () async {
    final orders = _FakeOrders(
      result: _placed(),
      error: StateError('network error'),
    );
    final cubit = _cubit(orders, branchId: 'branch-1');
    await cubit.load();

    expect(await cubit.placeOrder(items: [_line('p1')]), isFalse);
    final firstKey = orders.idempotencyKeys.single;
    orders.error = null;
    // A different line is a distinct logical purchase even while the former
    // request remains uncertain.
    expect(await cubit.placeOrder(items: [_line('p2')]), isTrue);
    expect(orders.idempotencyKeys[1], isNot(firstKey));
    await cubit.close();
  });

  test(
    'a concurrent confirmation is ignored while the first is pending',
    () async {
      final orders = _FakeOrders(result: _placed())
        ..pendingPlace = Completer<PlacedOrder>();
      final cubit = _cubit(orders, branchId: 'branch-1');
      await cubit.load();

      final first = cubit.placeOrder(items: [_line('p1')]);
      await Future<void>.delayed(Duration.zero);
      expect(await cubit.placeOrder(items: [_line('p1')]), isFalse);
      orders.pendingPlace!.complete(_placed());
      expect(await first, isTrue);

      expect(orders.idempotencyKeys, hasLength(1));
      await cubit.close();
    },
  );

  testWidgets(
    'a failed set-default shows a toast on the shipping addresses screen',
    (tester) async {
      await tester.pumpWidget(
        ToastificationWrapper(
          child: MaterialApp(
            home: BlocProvider<CheckoutCubit>(
              create: (_) => _cubit(
                _FakeOrders(result: _placed()),
                addressesRepository: _FakeAddresses([
                  const AddressModel(
                    id: 'a1',
                    label: 'Home',
                    details: 'Street 1',
                    isDefault: true,
                  ),
                  const AddressModel(
                    id: 'a2',
                    label: 'Work',
                    details: 'Street 2',
                  ),
                ])..setDefaultError = StateError('rpc failed'),
              ),
              child: const Scaffold(body: ShippingAddressesPageBody()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(S.setDefaultAddress));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text(S.addressSaveFailed), findsOneWidget);
    },
  );

  test(
    'a guest is rejected before order creation even when Supabase is not ready',
    () async {
      final orders = _FakeOrders(result: _placed());
      final cubit = _cubit(
        orders,
        branchId: 'branch-1',
        currentUserIdProvider: () => null,
      );
      await cubit.load();

      final placed = await cubit.placeOrder(
        items: [CartItem(product: _product('p1'))],
      );

      expect(placed, isFalse);
      expect(cubit.state.isPlacingOrder, isFalse);
      expect(cubit.state.orderErrorCopy, S.signIn);
      expect(orders.lines, isNull);

      await cubit.close();
    },
  );

  // ---------- The product discount on the invoice ----------

  test('the summary states the product discount of the cart', () async {
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(orders, branchId: 'branch-1');

    // A product that costs 90 after a 10 percent discount of 100.
    final discounted = CartItem(
      product: ProductModel(
        id: 'p1',
        name: 'Latte',
        price: 90,
        oldPrice: 100,
        appliedDiscountPercentage: 10,
        image: 'assets/images/p.png',
      ),
      quantity: 2,
    );

    final summary = cubit.summary(discounted.total, <CartItem>[discounted]);

    expect(summary.subtotal, closeTo(180, 0.001));
    expect(summary.productDiscount, closeTo(20, 0.001));
    expect(summary.total, closeTo(180, 0.001));

    await cubit.close();
  });

  test('a product without a discount states none', () async {
    final orders = _FakeOrders(result: _placed());
    final cubit = _cubit(orders, branchId: 'branch-1');

    final plain = CartItem(product: _product('p1'), quantity: 2);
    final summary = cubit.summary(plain.total, <CartItem>[plain]);

    expect(summary.productDiscount, 0);

    await cubit.close();
  });

  test('the invoice line reads the product discount from the order row', () {
    final line = OrderItemModel.fromDatabase(
      order: <String, dynamic>{
        'id': 'order-1',
        'order_number': 'ORD-1',
        'status': 'completed',
        'subtotal': '64.00',
        'discount_total': '12.80',
        'product_discount_total': '16.00',
        'delivery_fee': '0',
        'tax_total': '0',
        'grand_total': '51.20',
        'currency_code': 'SAR',
        'fulfillment_type': 'pickup',
        'placed_at': '2026-01-01T00:00:00.000Z',
      },
      item: <String, dynamic>{
        'id': 'line-1',
        'order_id': 'order-1',
        'product_id': 'p1',
        'product_name_ar': 'كابتشينو',
        'product_name_en': 'Cappuccino',
        'sku_snapshot': 'CF-002',
        'unit_price': '32.00',
        'quantity': 2,
        'line_total': '64.00',
        'discount_total': '12.80',
        'product_discount_total': '16.00',
        'options_key': '',
        'note': '',
      },
    );

    expect(line.productDiscountTotal, closeTo(16, 0.001));
    expect(line.lineProductDiscountTotal, closeTo(16, 0.001));
    // The coupon keeps its own figure.
    expect(line.discountTotal, closeTo(12.80, 0.001));
    expect(line.lineDiscountTotal, closeTo(12.80, 0.001));
  });
}
