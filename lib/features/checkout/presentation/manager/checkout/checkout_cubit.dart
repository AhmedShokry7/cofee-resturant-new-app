import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_copy.dart';
import 'package:new_coffee/core/observability/safe_diagnostics.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/marketing/data/marketing_event_recorder.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/addresses/data/address_book_editor.dart';
import 'package:new_coffee/features/addresses/data/model/address_model.dart';
import 'package:new_coffee/features/checkout/data/model/delivery_zone_model.dart';
import 'package:new_coffee/features/checkout/data/model/order_model.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:new_coffee/features/auth/data/repositories/demo_mode_repository.dart';
import 'package:new_coffee/features/payment/data/model/saved_card_model.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/features/addresses/data/repositories/address_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/delivery_zone_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/pickup_schedule_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';
import 'package:new_coffee/features/coupon/data/model/coupon_model.dart';
import 'package:new_coffee/features/coupon/data/repositories/coupon_repository.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/shared/utils/idempotency_key.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'checkout_state.dart';

const _checkoutRequestTimeout = Duration(seconds: 20);

class _CheckoutLoadValue<T> {
  const _CheckoutLoadValue.success(this.value)
    : error = null,
      stackTrace = null;
  const _CheckoutLoadValue.failure(this.error, this.stackTrace) : value = null;

  final T? value;
  final Object? error;
  final StackTrace? stackTrace;
}

Future<_CheckoutLoadValue<T>> _loadCheckoutValue<T>(
  Future<T> Function() load,
  Duration timeout,
) async {
  try {
    return _CheckoutLoadValue<T>.success(await load().timeout(timeout));
  } catch (error, stackTrace) {
    return _CheckoutLoadValue<T>.failure(error, stackTrace);
  }
}

PaymentMethodModel? _defaultPaymentMethod(List<PaymentMethodModel> methods) {
  for (final method in methods) {
    if (method.isOnline && method.canStartNewPayment) return method;
  }
  for (final method in methods) {
    if (method.canStartNewPayment) return method;
  }
  return null;
}

class CheckoutCubit extends Cubit<CheckoutState> {
  static const _quoteFailureMarker = 'failed';

  CheckoutCubit({
    required this._coupons,
    required AddressRepository addresses,
    required this._paymentMethods,
    required this._deliveryZoneRepository,
    required this._orders,
    this._cartCubit,
    this.branchCubit,
    DemoModeRepository? demoModeRepository,
    PickupScheduleRepository? pickupScheduleRepository,
    this.currentUserIdProvider,
    this.branchId,
    this.deferInitialLoad = false,
    this.requestTimeout = _checkoutRequestTimeout,
    DateTime Function()? pickupClock,
    MarketingEventRecorder? marketingEventRecorder,
  }) : _pickupClock = pickupClock ?? DateTime.now,
       _addresses = addresses,
       _demoMode = demoModeRepository ?? DemoModeRepository(),
       _pickupScheduleRepository =
           pickupScheduleRepository ?? const PickupScheduleRepository(),
       _marketingEvents =
           marketingEventRecorder ?? const SupabaseMarketingEventRecorder(),
       _addressBook = AddressBookEditor(repository: addresses),
       super(const CheckoutState()) {
    _customerIdentity = _currentOrderUserId;
    // The app-level cubit outlives checkout routes. Clear account-owned
    // addresses and saved-card selection as soon as the signed-in customer
    // changes, and let fresh reads belong only to the new identity.
    if (currentUserIdProvider == null && SupabaseService.isReady) {
      _authSubscription = SupabaseService.client.auth.onAuthStateChange.listen(
        _onAuthStateChanged,
      );
    }
    if (!deferInitialLoad) load();
  }

  final CouponRepository _coupons;
  final AddressRepository _addresses;
  final AddressBookEditor _addressBook;
  final PaymentMethodRepository _paymentMethods;
  final DemoModeRepository _demoMode;
  final PickupScheduleRepository _pickupScheduleRepository;
  final DateTime Function() _pickupClock;
  PickupToday? _pickupToday;
  DateTime pickupDisplayTime(DateTime slot) =>
      _pickupToday?.displayTime(slot) ?? slot;

  /// The clock the pickup schedule is judged against. Presentation reads it
  /// only to hide slots that have already passed; selection still validates
  /// against the same clock (and the server) inside [setScheduledPickup].
  DateTime get pickupNow => _pickupClock();
  final DeliveryZoneRepository _deliveryZoneRepository;
  final OrdersRepository _orders;
  final CartCubit? _cartCubit;

  /// App-wide branch choice, used only for the two automatic rules: nearest
  /// branch to the customer's address on first use, and remembering the
  /// branch of a completed purchase for the next checkout.
  final BranchCubit? branchCubit;
  final bool deferInitialLoad;
  final Duration requestTimeout;
  final String? Function()? currentUserIdProvider;
  final MarketingEventRecorder _marketingEvents;
  StreamSubscription<AuthState>? _authSubscription;
  String? _customerIdentity;
  int _customerIdentityGeneration = 0;
  String? _checkoutDraftIdentity;

  @override
  Future<void> close() async {
    ++_checkoutLoadGeneration;
    ++_deliveryZonesRequestId;
    ++_pickupDaysRequestId;
    ++_zoneResolutionRequestId;
    ++_couponGeneration;
    ++_quoteGeneration;
    await _authSubscription?.cancel();
    _authSubscription = null;
    await super.close();
  }

  @visibleForTesting
  bool applyCustomerIdentityTransition(String? identity) {
    if (identity == _customerIdentity) return false;
    _customerIdentity = identity;
    ++_customerIdentityGeneration;
    ++_checkoutLoadGeneration;
    ++_deliveryZonesRequestId;
    ++_pickupDaysRequestId;
    ++_zoneResolutionRequestId;
    ++_couponGeneration;
    ++_quoteGeneration;
    _requestedQuoteSignature = null;
    _latestCartSignature = null;
    _appliedCartSignature = null;
    _pendingCouponCode = null;
    _pendingCouponCartSignature = null;
    _checkoutDraftIdentity = null;
    _pendingDemoSignature = null;
    _pendingDemoIdempotencyKey = null;
    _pendingOrderSignature = null;
    _pendingOrderIdempotencyKey = null;
    _subscriptionRunId = null;
    _orderSubmissionInProgress = false;
    _paymentSelectionLocked = false;
    _branchChangeFuture = Future<void>.value();
    _loadWasStarted = false;
    emit(
      state.copyWith(
        addresses: const [],
        clearSelectedAddress: true,
        paymentMethods: const [],
        clearSelectedPaymentMethod: true,
        clearSelectedSavedCard: true,
        availableCoupons: const [],
        clearCoupon: true,
        isApplyingCoupon: false,
        clearCouponError: true,
        demoModeAuthorized: false,
        clearError: true,
        clearLastOrder: true,
        isLoading: true,
        isPlacingOrder: false,
        clearOrderError: true,
        clearOrderWarning: true,
        clearCheckoutQuote: true,
        quoteLoading: false,
        clearQuoteError: true,
        deliveryZones: const [],
        deliveryZonesLoading: false,
        deliveryZonesLoadFailed: false,
        deliveryZoneResolutionFailed: false,
        clearSelectedDeliveryZone: true,
        addressOutOfZone: false,
        deliveryBlocked: false,
        isResolvingZone: false,
        pickupAvailableDays: const [],
        pickupSlots: const [],
        clearScheduledPickup: true,
        pickupDaysLoading: false,
        pickupSlotsLoading: false,
        pickupDaysLoadFailed: false,
        pickupSlotsLoadFailed: false,
      ),
    );
    return true;
  }

  void _onAuthStateChanged(AuthState auth) {
    if (auth.event != AuthChangeEvent.signedIn &&
        auth.event != AuthChangeEvent.passwordRecovery &&
        auth.event != AuthChangeEvent.signedOut) {
      return;
    }
    final identity = auth.session?.user.id;
    if (applyCustomerIdentityTransition(identity)) {
      unawaited(load(force: true));
    }
  }

  /// Branch used for category-scoped coupon validation and delivery zones.
  String? branchId;
  int _deliveryZonesRequestId = 0;
  int _checkoutLoadGeneration = 0;
  Future<void>? _activeLoadFuture;
  bool _loadWasStarted = false;
  int _pickupDaysRequestId = 0;
  int _zoneResolutionRequestId = 0;
  Future<void> _branchChangeFuture = Future<void>.value();

  /// Starts checkout-only reads when the customer actually opens checkout.
  /// The app-wide branch/cart synchronizer constructs this cubit on home, so
  /// doing these reads in the constructor competes with the catalogue at boot.
  Future<void> ensureLoaded() {
    final active = _activeLoadFuture;
    if (active != null) return active;
    if (_loadWasStarted && state.error == null) return Future<void>.value();
    if (_loadWasStarted) return load(force: true);
    return load();
  }

  /// Refreshes today's schedule even when an older screen passes a cached day.
  Future<void> loadPickupSlots(DateTime date) => loadPickupDays();

  Future<void> loadPickupDays() async {
    final branch = branchId?.trim() ?? '';
    if (branch.isEmpty) return;
    final requestId = ++_pickupDaysRequestId;
    emit(
      state.copyWith(
        pickupDaysLoading: true,
        pickupSlotsLoading: true,
        pickupDaysLoadFailed: false,
        pickupSlotsLoadFailed: false,
      ),
    );
    try {
      final today = await _pickupScheduleRepository
          .today(branch)
          .timeout(requestTimeout);
      if (isClosed ||
          branchId?.trim() != branch ||
          requestId != _pickupDaysRequestId) {
        return;
      }
      final now = _pickupClock();
      if (!today.isCurrent(now)) throw StateError('Pickup day expired');
      _pickupToday = today;
      final times = today.slots
          .where(
            (s) =>
                s.remaining > 0 &&
                s.startsAt.isAfter(now) &&
                !s.startsAt.isBefore(today.startsAt) &&
                s.startsAt.isBefore(today.endsAt),
          )
          .map((s) => s.startsAt)
          .toList(growable: false);
      final scheduled = state.scheduledPickup;
      final initialScheduledPickup =
          state.pickupScheduleSelected && scheduled == null && times.isNotEmpty
          ? times.first
          : null;
      emit(
        state.copyWith(
          pickupDaysLoading: false,
          pickupSlotsLoading: false,
          pickupDaysLoadFailed: false,
          pickupSlotsLoadFailed: false,
          pickupAvailableDays: [today.serviceDate],
          pickupSlots: times,
          scheduledPickup: initialScheduledPickup,
          clearScheduledPickup:
              scheduled != null &&
              !times.any((s) => s.isAtSameMomentAs(scheduled)),
        ),
      );
    } catch (error) {
      SafeDiagnostics.recordFailure(
        operation: 'checkout.pickup_today',
        error: error,
      );
      if (!isClosed &&
          branchId?.trim() == branch &&
          requestId == _pickupDaysRequestId) {
        emit(
          state.copyWith(
            pickupDaysLoading: false,
            pickupSlotsLoading: false,
            pickupDaysLoadFailed: true,
            pickupSlotsLoadFailed: true,
          ),
        );
      }
    }
  }

  void setScheduledPickup(DateTime? value) {
    if (value != null &&
        (!(_pickupToday?.isCurrent(_pickupClock()) ?? false) ||
            !value.isAfter(_pickupClock()) ||
            !state.pickupSlots.any((slot) => slot.isAtSameMomentAs(value)))) {
      return;
    }
    emit(
      state.copyWith(
        scheduledPickup: value,
        clearScheduledPickup: value == null,
        pickupScheduleSelected: value != null,
      ),
    );
  }

  void enablePickupScheduling() => emit(
    state.copyWith(pickupScheduleSelected: true, clearScheduledPickup: true),
  );

  /// Monotonic id of the newest coupon validation.
  ///
  /// Only the newest call may write the applied coupon, so a slow earlier
  /// request can never overwrite a newer answer or resurrect a coupon the cart
  /// has since outgrown.
  int _couponGeneration = 0;

  /// Cart the coupon in state was approved for, and the latest cart reported by
  /// the app. A mismatch means the approval is stale and is dropped.
  String? _appliedCartSignature;
  String? _latestCartSignature;
  String? _pendingCouponCode;
  String? _pendingCouponCartSignature;

  /// Retained after an ambiguous network failure so retrying the same purchase
  /// reuses the same server idempotency key. A changed request gets a new key.
  String? _pendingOrderSignature;
  String? _pendingOrderIdempotencyKey;
  String? _loadedAttemptUserId;
  bool _orderSubmissionInProgress = false;
  bool _paymentSelectionLocked = false;
  String? _pendingDemoSignature;
  String? _pendingDemoIdempotencyKey;
  String? _subscriptionRunId;
  int _quoteGeneration = 0;
  String? _requestedQuoteSignature;

  bool get _cartSnapshotPending =>
      _cartCubit?.isRefreshingSnapshot == true ||
      _cartCubit?.isBranchChanging == true ||
      _cartCubit?.state.isLoading == true;

  void _deferCheckoutQuote() {
    ++_quoteGeneration;
    _requestedQuoteSignature = null;
    if (state.checkoutQuote != null ||
        state.quoteLoading ||
        state.quoteError != null) {
      emit(
        state.copyWith(
          clearCheckoutQuote: true,
          quoteLoading: false,
          clearQuoteError: true,
        ),
      );
    }
  }

  /// Refresh the exact cart/zone/coupon quote from the authoritative checkout
  /// transaction. Repeated widget rebuilds with the same inputs do no work.
  Future<void> refreshCheckoutQuote(
    List<CartItem> items, {
    bool forceRetry = false,
  }) async {
    if (isClosed) return;
    final branch = branchId?.trim() ?? '';
    final cartCubit = _cartCubit;
    // A branch selection starts an asynchronous cart load. These are missing
    // inputs, not a failed server quote. Do not pin a failed signature before
    // the cart's ready emission can schedule the actual quote.
    if (branch.isEmpty ||
        items.isEmpty ||
        (cartCubit != null &&
            (_cartSnapshotPending || cartCubit.branchId?.trim() != branch))) {
      _deferCheckoutQuote();
      return;
    }
    final delivery = state.fulfillment.isDelivery;
    var signature = _quoteSignature(items);
    final knownMinimumStillMatchesRevision =
        state.quoteErrorReason == AppCopy.deliveryMinimumNotMet &&
        state.quoteErrorCartRevision == _cartCubit?.serverRevision;
    final knownPhoneRequirementStillMatchesSignature =
        state.quoteErrorReason == AppCopy.checkoutContactPhoneRequired &&
        _requestedQuoteSignature == signature;
    if (forceRetry &&
        knownMinimumStillMatchesRevision &&
        _requestedQuoteSignature == signature) {
      // A known business rejection cannot be fixed by repeating the same
      // quote. A changed cart/zone produces a new signature and is still read.
      return;
    }
    if (!forceRetry &&
        _requestedQuoteSignature == signature &&
        (state.quoteLoading ||
            hasCurrentQuote(items) ||
            (state.quoteError != null &&
                (state.quoteErrorReason == null ||
                    knownMinimumStillMatchesRevision ||
                    knownPhoneRequirementStillMatchesSignature)))) {
      return;
    }
    // Claim the request before awaiting cart synchronization. Cart and checkout
    // listeners can both emit while a pending cart mutation is being flushed;
    // without this guard each emission retries the same stale server revision.
    _requestedQuoteSignature = signature;
    final generation = ++_quoteGeneration;
    emit(
      state.copyWith(
        clearCheckoutQuote: true,
        quoteLoading: true,
        clearQuoteError: true,
      ),
    );

    int? cartRevision;
    try {
      if (cartCubit != null) {
        if (cartCubit.branchId?.trim() != branch) {
          throw StateError('The cart branch does not match checkout.');
        }
        await cartCubit.flushServerSync().timeout(requestTimeout);
        if (isClosed || generation != _quoteGeneration) return;
        if (_cartSnapshotPending) {
          _deferCheckoutQuote();
          return;
        }
        if (forceRetry && !cartCubit.hasPendingServerChanges) {
          await cartCubit.refreshSnapshotForQuote().timeout(requestTimeout);
          if (isClosed || generation != _quoteGeneration) return;
          if (_cartSnapshotPending) {
            _deferCheckoutQuote();
            return;
          }
        }
        if (cartCubit.hasPendingServerChanges ||
            cartCubit.serverRevision == null) {
          throw StateError('The cart must sync before checkout can be quoted.');
        }
        items = cartCubit.state.items;
        cartRevision = cartCubit.serverRevision;
      }
      if (!state.demoModeAuthorized &&
          _orders is CheckoutQuoteRepository &&
          cartCubit == null &&
          SupabaseService.isReady &&
          SupabaseService.isSignedIn) {
        throw StateError('A server cart is required before checkout quoting.');
      }
    } catch (error, stackTrace) {
      if (!isClosed && generation == _quoteGeneration && _cartSnapshotPending) {
        _deferCheckoutQuote();
        return;
      }
      if (!isClosed && generation == _quoteGeneration) {
        SafeDiagnostics.recordFailure(
          operation: 'checkout.quote.cart_sync',
          error: error,
        );
        emit(
          state.copyWith(
            clearCheckoutQuote: true,
            quoteLoading: false,
            quoteError: _quoteFailureMarker,
          ),
        );
        addError(error, stackTrace);
      }
      return;
    }

    signature = _quoteSignature(items);
    _requestedQuoteSignature = signature;
    if (branch.isEmpty ||
        items.isEmpty ||
        state.isResolvingZone ||
        (delivery &&
            (state.addressOutOfZone ||
                state.selectedDeliveryZone == null ||
                state.selectedAddress == null))) {
      _requestedQuoteSignature = null;
      if (state.checkoutQuote != null ||
          state.quoteLoading ||
          state.quoteError != null) {
        _quoteGeneration++;
        emit(
          state.copyWith(
            clearCheckoutQuote: true,
            quoteLoading: false,
            clearQuoteError: true,
          ),
        );
      }
      return;
    }
    try {
      final serverQuoteRepository =
          !state.demoModeAuthorized &&
              _currentOrderUserId != null &&
              cartCubit != null &&
              _orders is CheckoutQuoteRepository
          ? _orders as CheckoutQuoteRepository
          : null;
      if (serverQuoteRepository != null && cartRevision == null) {
        throw StateError('A server cart revision is required for checkout.');
      }
      final quote = serverQuoteRepository != null
          ? await serverQuoteRepository
                .quoteCheckout(
                  branchId: branch,
                  lines: _lines(items),
                  fulfillmentType: state.fulfillment.value,
                  deliveryZoneId: delivery
                      ? state.selectedDeliveryZone!.id
                      : null,
                  addressId: delivery ? state.selectedAddress!.id : null,
                  couponCode: state.appliedCoupon?.coupon.code,
                  expectedCartRevision: cartRevision!,
                )
                .timeout(requestTimeout)
          : _localPreviewQuote(items);
      if (isClosed || generation != _quoteGeneration) return;
      if (_cartSnapshotPending) {
        _deferCheckoutQuote();
        return;
      }
      // A successful authoritative quote is the source of truth for this
      // comparison. Do not block on cached cart prices before asking the server.
      if (serverQuoteRepository != null &&
          delivery &&
          quote.subtotal < state.minimumOrderAmount) {
        emit(
          state.copyWith(
            clearCheckoutQuote: true,
            quoteLoading: false,
            quoteError: _quoteFailureMarker,
            quoteErrorReason: AppCopy.deliveryMinimumNotMet,
            quoteErrorCartRevision: cartRevision,
          ),
        );
        return;
      }
      if (serverQuoteRepository != null &&
          (quote.cartRevision == null ||
              quote.cartRevision! < cartRevision! ||
              cartCubit!.serverRevision != cartRevision ||
              cartCubit.hasPendingServerChanges)) {
        throw StateError('A versioned cart quote is required for checkout.');
      }
      final approvedCoupon = state.appliedCoupon;
      final couponDiscountChanged =
          approvedCoupon != null &&
          (approvedCoupon.discount - quote.discountTotal).abs() > 0.005;
      if (approvedCoupon != null &&
          couponDiscountChanged &&
          quote.discountTotal <= 0.005) {
        // Validation is an earlier answer. The checkout quote is authoritative
        // for the current revision, and it says this coupon no longer applies.
        // Remove the code and quote again without it before allowing payment.
        _appliedCartSignature = null;
        _requestedQuoteSignature = null;
        _quoteGeneration++;
        emit(
          state.copyWith(
            clearCoupon: true,
            couponError: AppCopy.couponNotAppliedAtCheckout,
            clearCheckoutQuote: true,
            quoteLoading: false,
            clearQuoteError: true,
          ),
        );
        return;
      }
      if (serverQuoteRepository != null) {
        cartCubit!.acceptServerRevision(quote.cartRevision!);
      }
      final effectiveCoupon = approvedCoupon != null && couponDiscountChanged
          ? ValidatedCoupon(
              coupon: approvedCoupon.coupon,
              discount: quote.discountTotal,
              subtotal: quote.subtotal,
              cartRevision: quote.cartRevision,
            )
          : approvedCoupon;
      emit(
        state.copyWith(
          checkoutQuote: quote,
          appliedCoupon: effectiveCoupon,
          quoteLoading: false,
          couponError: couponDiscountChanged
              ? AppCopy.couponDiscountUpdated
              : null,
          clearQuoteError: true,
          clearCouponError: !couponDiscountChanged,
        ),
      );
    } catch (error, stackTrace) {
      if (isClosed || generation != _quoteGeneration) return;
      if (_cartSnapshotPending) {
        _deferCheckoutQuote();
        return;
      }
      if (state.appliedCoupon != null &&
          error is PostgrestException &&
          error.code == '23514' &&
          error.message.toLowerCase().contains('coupon')) {
        removeCoupon();
        emit(state.copyWith(couponError: AppCopy.couponNotAppliedAtCheckout));
        await refreshCheckoutQuote(items, forceRetry: true);
        return;
      }
      SafeDiagnostics.recordFailure(operation: 'checkout.quote', error: error);
      emit(
        state.copyWith(
          clearCheckoutQuote: true,
          quoteLoading: false,
          quoteError: _quoteFailureMarker,
          quoteErrorReason: _isContactPhoneRequired(error)
              ? AppCopy.checkoutContactPhoneRequired
              : delivery && _isDeliveryMinimumFailure(error)
              ? AppCopy.deliveryMinimumNotMet
              : null,
          quoteErrorCartRevision: delivery && _isDeliveryMinimumFailure(error)
              ? cartRevision
              : null,
        ),
      );
      addError(error, stackTrace);
    }
  }

  /// True when the displayed quote still names the exact checkout inputs and
  /// the live cart revision. Local previews are explicitly non-authoritative.
  bool hasCurrentQuote(
    List<CartItem> items, {
    bool requireAuthoritative = false,
  }) {
    final quote = state.checkoutQuote;
    if (quote == null ||
        state.isApplyingCoupon ||
        state.quoteLoading ||
        state.quoteError != null ||
        _requestedQuoteSignature != _quoteSignature(items)) {
      return false;
    }
    final serverBacked =
        !state.demoModeAuthorized && _orders is CheckoutQuoteRepository;
    if (serverBacked) {
      final cartCubit = _cartCubit;
      return cartCubit != null &&
          quote.cartRevision != null &&
          quote.cartRevision == cartCubit.serverRevision &&
          !cartCubit.hasPendingServerChanges;
    }
    return !requireAuthoritative;
  }

  /// A scheduled pickup may only be submitted while the selected slot is in
  /// the latest successful server response. Cached slots are not confirmation.
  bool get hasConfirmedPickupSchedule {
    if (!state.pickupScheduleSelected) return true;
    final scheduled = state.scheduledPickup;
    return (_pickupToday?.isCurrent(_pickupClock()) ?? false) &&
        scheduled != null &&
        scheduled.isAfter(_pickupClock()) &&
        !state.pickupDaysLoading &&
        !state.pickupDaysLoadFailed &&
        !state.pickupSlotsLoading &&
        !state.pickupSlotsLoadFailed &&
        state.pickupSlots.any((slot) => slot.isAtSameMomentAs(scheduled));
  }

  /// The quote RPC enforces the delivery minimum before it can return a quote.
  /// Keep that expected business rejection separate from a transient failure so
  /// Checkout does not ask the customer to retry an unchanged, ineligible cart.
  bool _isDeliveryMinimumFailure(Object error) {
    if (error is! PostgrestException || error.code != '23514') return false;
    return error.message.toLowerCase().contains('delivery minimum');
  }

  bool _isContactPhoneRequired(Object error) =>
      error is PostgrestException &&
      error.code == '42501' &&
      error.message.toLowerCase().contains('valid contact phone required');

  CheckoutQuote _localPreviewQuote(List<CartItem> items) {
    final subtotal = items.fold<double>(0, (sum, item) => sum + item.total);
    final discount = discountFor(subtotal);
    final fee = state.payableDeliveryFee;
    return CheckoutQuote(
      subtotal: subtotal,
      discountTotal: discount,
      deliveryFee: fee,
      taxTotal: 0,
      grandTotal: (subtotal - discount + fee)
          .clamp(0, double.infinity)
          .toDouble(),
      currencyCode: '',
      productDiscountTotal: _productDiscountFor(items),
    );
  }

  /// The product discount of the cart, from the prices the customer sees.
  ///
  /// The server states the figure on the quote; this is the local estimate of
  /// the same thing, used when there is no quote.
  double _productDiscountFor(List<CartItem> items) {
    var total = 0.0;
    for (final item in items) {
      final oldPrice = item.product.oldPrice;
      if (oldPrice == null) continue;
      final effectiveUnit = item.effectiveUnit;
      // A variant carries the option deltas on top of the product price, so
      // the price before the discount of the variant is the price before the
      // discount of the product plus the same deltas.
      final oldUnit = oldPrice + (effectiveUnit - item.product.price);
      if (oldUnit > effectiveUnit) {
        total += (oldUnit - effectiveUnit) * item.quantity;
      }
    }
    return total;
  }

  Future<void> load({bool force = false}) {
    final active = _activeLoadFuture;
    if (!force && active != null) return active;
    _loadWasStarted = true;
    final generation = ++_checkoutLoadGeneration;
    late final Future<void> tracked;
    tracked = _performLoad(generation).whenComplete(() {
      if (identical(_activeLoadFuture, tracked)) _activeLoadFuture = null;
    });
    _activeLoadFuture = tracked;
    return tracked;
  }

  Future<void> _performLoad(int generation) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    final addressesFuture =
        _loadCheckoutValue(_addresses.listAddresses, requestTimeout).then((
          result,
        ) {
          if (!isClosed &&
              generation == _checkoutLoadGeneration &&
              result.value != null) {
            final previousAddress = state.selectedAddress;
            final addresses = result.value!;
            final selected = _preserveAddressSelection(addresses);
            emit(
              state.copyWith(
                addresses: addresses,
                selectedAddress: selected,
                clearSelectedAddress: selected == null,
              ),
            );
            _autoSelectBranchForAddress(selected);
            if (selected?.id != previousAddress?.id ||
                selected?.latitude != previousAddress?.latitude ||
                selected?.longitude != previousAddress?.longitude) {
              resolveZoneForSelectedAddress();
            }
          }
          return result;
        });
    final couponsFuture =
        _loadCheckoutValue(_coupons.activeCoupons, requestTimeout).then((
          result,
        ) {
          if (!isClosed &&
              generation == _checkoutLoadGeneration &&
              result.value != null) {
            emit(state.copyWith(availableCoupons: result.value!));
          }
          return result;
        });
    List<PaymentMethodModel>? regularMethods;
    final regularMethodsFuture =
        _loadCheckoutValue(_paymentMethods.activeMethods, requestTimeout).then((
          result,
        ) {
          regularMethods = result.value;
          if (!isClosed &&
              generation == _checkoutLoadGeneration &&
              result.value != null &&
              !state.demoModeAuthorized) {
            _installPaymentMethods(result.value!, demoModeAuthorized: false);
          }
          return result;
        });
    final demoAuthorizationFuture =
        _loadCheckoutValue(
          _isCurrentDemoCustomerAuthorized,
          requestTimeout,
        ).then((result) {
          if (!isClosed && generation == _checkoutLoadGeneration) {
            final authorized = result.value ?? false;
            if (authorized) {
              _installPaymentMethods(
                _demoPaymentMethods,
                demoModeAuthorized: true,
              );
            } else if (regularMethods != null) {
              _installPaymentMethods(
                regularMethods!,
                demoModeAuthorized: false,
              );
            } else {
              emit(
                state.copyWith(
                  demoModeAuthorized: false,
                  paymentMethods: const [],
                  clearSelectedPaymentMethod: true,
                  clearSelectedSavedCard: true,
                ),
              );
            }
          }
          return result;
        });
    final methodsFuture =
        Future.wait([regularMethodsFuture, demoAuthorizationFuture])
            .then((results) {
              return (
                results[0] as _CheckoutLoadValue<List<PaymentMethodModel>>,
                results[1] as _CheckoutLoadValue<bool>,
              );
            });
    // The three form reads and delivery-zone discovery update independently.
    // Their state is emitted as each finishes; the caller's completion only
    // means that all bounded reads for this load have settled.
    final zonesFuture = _loadDeliveryZones();

    final results = await Future.wait([
      addressesFuture,
      couponsFuture,
      methodsFuture,
    ]);
    if (isClosed || generation != _checkoutLoadGeneration) return;
    final addressResult = results[0] as _CheckoutLoadValue<List<AddressModel>>;
    final couponResult = results[1] as _CheckoutLoadValue<List<CouponModel>>;
    final methodsResult =
        results[2]
            as (
              _CheckoutLoadValue<List<PaymentMethodModel>>,
              _CheckoutLoadValue<bool>,
            );
    final demoModeAuthorized = methodsResult.$2.value ?? false;
    final failures = [
      addressResult,
      if (!demoModeAuthorized) methodsResult.$1,
      couponResult,
    ].where((result) => result.error != null).toList();
    emit(
      state.copyWith(
        isLoading: false,
        error: failures.isEmpty ? null : AppCopy.couldNotLoadCheckout,
        clearError: failures.isEmpty,
      ),
    );
    for (final failure in failures) {
      addError(failure.error!, failure.stackTrace!);
    }
    await zonesFuture;
  }

  AddressModel? _preserveAddressSelection(List<AddressModel> addresses) {
    final currentId = state.selectedAddress?.id;
    for (final address in addresses) {
      if (address.id == currentId) return address;
    }
    return _pickInitial(addresses);
  }

  PaymentMethodModel? _preservePaymentSelection(
    List<PaymentMethodModel> methods, {
    required bool demoModeAuthorized,
  }) {
    final currentId = state.selectedPaymentMethod?.id;
    for (final method in methods) {
      if (method.id == currentId && method.canStartNewPayment) return method;
    }
    if (demoModeAuthorized) return methods.isEmpty ? null : methods.first;
    return _defaultPaymentMethod(methods);
  }

  static const List<PaymentMethodModel> _demoPaymentMethods = [
    PaymentMethodModel(
      id: 'demo-cash',
      label: 'Simulated cash on delivery',
      labelAr: 'محاكاة الدفع عند الاستلام',
      labelEn: 'Simulated cash on delivery',
      code: 'demo_cash',
    ),
    PaymentMethodModel(
      id: 'demo-sandbox',
      label: 'Sandbox payment simulation',
      labelAr: 'محاكاة دفع Sandbox',
      labelEn: 'Sandbox payment simulation',
      code: 'demo_sandbox',
      isOnline: true,
    ),
  ];

  void _installPaymentMethods(
    List<PaymentMethodModel> methods, {
    required bool demoModeAuthorized,
  }) {
    final selected = _preservePaymentSelection(
      methods,
      demoModeAuthorized: demoModeAuthorized,
    );
    emit(
      state.copyWith(
        paymentMethods: methods,
        demoModeAuthorized: demoModeAuthorized,
        selectedPaymentMethod: selected,
        clearSelectedPaymentMethod: selected == null,
        clearSelectedSavedCard:
            demoModeAuthorized ||
            selected?.isCardMethod != true ||
            selected?.id != state.selectedPaymentMethod?.id,
      ),
    );
  }

  /// Loads the zones the current branch serves.
  ///
  /// An empty list and a failed load are kept apart: the former means the branch
  /// genuinely serves no zones, the latter (a missing bridge, network or
  /// permission error) means we could not tell. Both fall back to pickup, but
  /// the failure is recorded in the state and logged so it is not silent.
  Future<void> _loadDeliveryZones() async {
    final requestId = ++_deliveryZonesRequestId;
    final branch = branchId?.trim() ?? '';
    final previousZone = state.selectedDeliveryZone;
    emit(
      state.copyWith(
        deliveryZonesLoading: branch.isNotEmpty,
        deliveryZones: const [],
        deliveryZonesLoadFailed: false,
        deliveryZoneResolutionFailed: false,
        addressOutOfZone: false,
        deliveryBlocked: false,
      ),
    );
    if (branch.isEmpty) {
      if (isClosed || requestId != _deliveryZonesRequestId) return;
      emit(
        state.copyWith(
          deliveryZonesLoading: false,
          deliveryZonesLoadFailed: false,
          deliveryZoneResolutionFailed: false,
          clearSelectedDeliveryZone: true,
        ),
      );
      return;
    }
    try {
      final zones = await _deliveryZoneRepository
          .zonesForBranch(branch)
          .timeout(requestTimeout);
      if (isClosed || requestId != _deliveryZonesRequestId) return;
      final hasZones = zones.isNotEmpty;
      final selectedZone = hasZones
          ? zones.firstWhere(
              (zone) => zone.id == previousZone?.id,
              orElse: () => zones.first,
            )
          : null;
      emit(
        state.copyWith(
          deliveryZones: zones,
          deliveryZonesLoading: false,
          deliveryZonesLoadFailed: false,
          deliveryZoneResolutionFailed: false,
          selectedDeliveryZone: selectedZone,
          clearSelectedDeliveryZone: !hasZones,
          deliveryBlocked: !hasZones && state.fulfillment.isDelivery,
          orderError: !hasZones && state.fulfillment.isDelivery
              ? AppCopy.deliveryUnavailable
              : null,
          clearOrderError: hasZones || !state.fulfillment.isDelivery,
        ),
      );
      if (hasZones) await resolveZoneForSelectedAddress();
    } catch (error, stackTrace) {
      if (isClosed || requestId != _deliveryZonesRequestId) return;
      emit(
        state.copyWith(
          deliveryZones: const [],
          deliveryZonesLoading: false,
          deliveryZonesLoadFailed: true,
          deliveryZoneResolutionFailed: false,
          clearSelectedDeliveryZone: true,
          deliveryBlocked: state.fulfillment.isDelivery,
          orderError: state.fulfillment.isDelivery
              ? AppCopy.deliveryUnavailableError
              : null,
          clearOrderError: !state.fulfillment.isDelivery,
        ),
      );
      // Keep the operation and failure type in logs without exposing provider
      // or backend error details. The Bloc error retains the original trace.
      if (kDebugMode) {
        SafeDiagnostics.recordFailure(
          operation: 'checkout.delivery_zones',
          error: error,
        );
      }
      addError(error, stackTrace);
    }
  }

  Future<void> loadCoupons() async {
    try {
      final coupons = await _coupons.activeCoupons().timeout(requestTimeout);
      if (isClosed) return;
      emit(state.copyWith(availableCoupons: coupons, clearCouponError: true));
    } catch (error, stackTrace) {
      if (isClosed) return;
      emit(state.copyWith(couponError: AppCopy.couponCheckFailed));
      addError(error, stackTrace);
    }
  }

  void setBranch(String? branchId) {
    if (branchId?.trim() == this.branchId?.trim()) {
      return;
    }
    this.branchId = branchId;
    _quoteGeneration++;
    _requestedQuoteSignature = null;
    _zoneResolutionRequestId++;
    _pickupDaysRequestId++;
    _pickupToday = null;
    emit(
      state.copyWith(
        clearCheckoutQuote: true,
        quoteLoading: false,
        clearQuoteError: true,
        pickupAvailableDays: const [],
        pickupSlots: const [],
        pickupDaysLoading: false,
        pickupDaysLoadFailed: false,
        pickupSlotsLoading: false,
        pickupSlotsLoadFailed: false,
        clearScheduledPickup: true,
        deliveryZones: const [],
        deliveryZonesLoading: false,
        clearSelectedDeliveryZone: true,
        deliveryZonesLoadFailed: false,
        deliveryZoneResolutionFailed: false,
        deliveryBlocked: false,
        addressOutOfZone: false,
        isResolvingZone: false,
      ),
    );
    final pickupReload = state.pickupScheduleSelected
        ? loadPickupDays()
        : Future<void>.value();
    // A category-scoped coupon can become valid or invalid at another branch,
    // so a stored approval never silently follows a branch change. The same is
    // true for delivery zones, which are branch-specific.
    if (state.appliedCoupon != null || state.isApplyingCoupon) removeCoupon();
    _branchChangeFuture = Future.wait([pickupReload, _loadDeliveryZones()])
        .then((_) {});
  }

  /// Prepares the regular checkout screens for one due subscription run.
  /// The run is linked to the order only when the normal checkout RPC succeeds.
  Future<void> prepareSubscriptionOrder({
    required String runId,
    required String targetBranchId,
    required String fulfillmentType,
    String? addressId,
  }) async {
    if (state.isLoading) await load();
    if (isClosed) return;

    final targetBranch = targetBranchId.trim();
    if (targetBranch.isEmpty) throw StateError('Subscription branch missing');
    if (branchId != targetBranch) {
      setBranch(targetBranch);
      await _branchChangeFuture;
    }

    final requestedFulfillment = fulfillmentType == 'delivery'
        ? FulfillmentType.delivery
        : FulfillmentType.pickup;
    if (requestedFulfillment.isDelivery) {
      if (!setFulfillment(FulfillmentType.delivery)) {
        throw StateError('Subscription delivery is unavailable');
      }
      final address = state.addresses.where((item) => item.id == addressId);
      if (address.isEmpty) throw StateError('Subscription address unavailable');
      selectAddress(address.first);
      await resolveZoneForSelectedAddress();
      if (state.addressOutOfZone || state.selectedDeliveryZone == null) {
        throw StateError('Subscription address is outside delivery zones');
      }
    } else {
      setFulfillment(FulfillmentType.pickup);
    }
    _subscriptionRunId = runId;
  }

  void clearSubscriptionOrder() {
    _subscriptionRunId = null;
  }

  /// Switches between pickup and delivery. Delivery is refused when the branch
  /// serves no zone (or the zones could not be loaded), rather than producing an
  /// order the server would reject.
  ///
  /// A refused delivery request is remembered in [CheckoutState.deliveryBlocked]
  /// so the shopper cannot then confirm a pickup order believing they picked
  /// delivery. Returns true only when the selection actually changed.
  bool setFulfillment(FulfillmentType fulfillment) {
    if (state.fulfillment == fulfillment) {
      // Re-selecting pickup clears a pending "delivery unavailable" block so
      // checkout can proceed after the shopper explicitly chooses pickup.
      if (!fulfillment.isDelivery && state.deliveryBlocked) {
        emit(state.copyWith(deliveryBlocked: false, clearOrderError: true));
      }
      return true;
    }
    if (fulfillment.isDelivery && state.deliveryZonesLoading) {
      emit(
        state.copyWith(
          fulfillment: fulfillment,
          deliveryBlocked: true,
          orderError: AppCopy.deliveryCheckingAvailability,
          clearSelectedDeliveryZone: true,
          clearScheduledPickup: true,
          pickupScheduleSelected: false,
          pickupSlots: const [],
          clearOrderWarning: true,
        ),
      );
      return true;
    }
    if (fulfillment.isDelivery &&
        (state.deliveryZones.isEmpty || state.deliveryZoneResolutionFailed)) {
      emit(
        state.copyWith(
          deliveryBlocked: true,
          orderError: state.deliveryZoneResolutionFailed
              ? AppCopy.deliveryZoneResolutionFailed
              : state.deliveryZonesLoadFailed
              ? AppCopy.deliveryUnavailableError
              : AppCopy.deliveryUnavailable,
        ),
      );
      return false;
    }
    emit(
      state.copyWith(
        fulfillment: fulfillment,
        deliveryBlocked: false,
        clearOrderError: true,
        selectedDeliveryZone: fulfillment.isDelivery
            ? (state.selectedDeliveryZone ?? state.deliveryZones.first)
            : null,
        clearScheduledPickup: fulfillment.isDelivery,
        pickupScheduleSelected: fulfillment.isDelivery
            ? false
            : state.pickupScheduleSelected,
        pickupSlots: fulfillment.isDelivery ? const [] : state.pickupSlots,
      ),
    );
    return true;
  }

  void selectDeliveryZone(DeliveryZone zone) {
    emit(
      state.copyWith(
        fulfillment: FulfillmentType.delivery,
        deliveryBlocked: false,
        deliveryZoneResolutionFailed: false,
        // A hand-picked zone overrides the automatic answer, so the out-of-area
        // flag is cleared: the customer has said which zone they mean.
        addressOutOfZone: false,
        selectedDeliveryZone: zone,
        clearOrderError: true,
      ),
    );
  }

  /// Which zone serves the selected address.
  ///
  /// Called whenever the address changes. The answer drives three things: the
  /// fee shown in the summary, whether delivery is offered at all for this
  /// address, and whether the zone dropdown is still needed.
  ///
  /// An address with no coordinates cannot be placed on a map, so it keeps the
  /// manual choice — that is the documented fallback for addresses saved before
  /// the map picker existed, and refusing them would strand those customers.
  Future<void> resolveZoneForSelectedAddress() async {
    final requestId = ++_zoneResolutionRequestId;
    final address = state.selectedAddress;
    final latitude = address?.latitude;
    final longitude = address?.longitude;
    final branch = branchId?.trim() ?? '';

    if (address == null || branch.isEmpty) {
      if (!isClosed && requestId == _zoneResolutionRequestId) {
        emit(
          state.copyWith(
            addressOutOfZone: false,
            isResolvingZone: false,
            deliveryZoneResolutionFailed: false,
          ),
        );
      }
      return;
    }
    if (latitude == null || longitude == null) {
      // Addresses saved without coordinates keep the manually selected zone:
      // the customer can still choose delivery, and the branch's configured
      // zones apply.
      if (!isClosed && requestId == _zoneResolutionRequestId) {
        emit(
          state.copyWith(
            addressOutOfZone: false,
            isResolvingZone: false,
            deliveryZoneResolutionFailed: false,
          ),
        );
      }
      return;
    }
    if (state.deliveryZonesLoading) {
      emit(state.copyWith(isResolvingZone: false));
      return;
    }

    // The branch's configured delivery zones are authoritative. A fixed
    // client-side radius here used to contradict those zones (and could reject
    // a valid address even though the database would accept its order).
    emit(
      state.copyWith(
        isResolvingZone: true,
        deliveryZoneResolutionFailed: false,
        deliveryBlocked: false,
        clearOrderError: true,
      ),
    );
    try {
      final zones = await _deliveryZoneRepository
          .zonesForPoint(
            branchId: branch,
            latitude: latitude,
            longitude: longitude,
          )
          .timeout(requestTimeout);
      if (isClosed || requestId != _zoneResolutionRequestId) return;
      // The address or branch moved on while this was in flight; a newer
      // resolution owns the state.
      if (state.selectedAddress?.id != address.id ||
          state.selectedAddress?.latitude != latitude ||
          state.selectedAddress?.longitude != longitude ||
          branchId?.trim() != branch) {
        return;
      }
      emit(
        state.copyWith(
          isResolvingZone: false,
          deliveryZoneResolutionFailed: false,
          deliveryBlocked: false,
          addressOutOfZone: zones.isEmpty,
          // Nearest zone wins. `deliveryZones` still holds the full list so a
          // customer outside every zone can pick one by hand if they insist.
          selectedDeliveryZone: zones.isEmpty
              ? null
              : zones.firstWhere(
                  (zone) => zone.id == state.selectedDeliveryZone?.id,
                  orElse: () => zones.first,
                ),
          clearSelectedDeliveryZone: zones.isEmpty,
        ),
      );
    } catch (error, stackTrace) {
      if (isClosed || requestId != _zoneResolutionRequestId) return;
      // We could not tell. Not the same as "out of area", so the previous
      // selection stands and the customer keeps manual choice.
      emit(
        state.copyWith(
          isResolvingZone: false,
          addressOutOfZone: false,
          deliveryZoneResolutionFailed: true,
          deliveryBlocked: state.fulfillment.isDelivery,
          orderError: state.fulfillment.isDelivery
              ? AppCopy.deliveryZoneResolutionFailed
              : null,
          clearOrderError: !state.fulfillment.isDelivery,
        ),
      );
      addError(error, stackTrace);
    }
  }

  /// Chooses which saved card pays for this order.
  ///
  /// Null clears the choice and the hosted card form opens at payment time as
  /// before. Setting a card means the checkout charges it directly, so a
  /// customer who saved a card is never asked to type it again.
  void selectSavedCard(SavedCardModel? card) {
    if (_paymentSelectionLocked || state.demoModeAuthorized) return;
    if (card == null) {
      emit(state.copyWith(clearSelectedSavedCard: true));
      return;
    }
    final code = card.brand == CardBrand.mada ? 'mada' : 'card';
    final method = state.paymentMethods.where((item) => item.code == code);
    if (method.isEmpty || !method.first.isAvailableOnThisDevice) return;
    emit(
      state.copyWith(
        selectedSavedCard: card,
        selectedPaymentMethod: method.first,
      ),
    );
  }

  /// Adopts an address list owned by someone else.
  ///
  /// `identity.customer_addresses` is currently mirrored into two cubits: this
  /// one and `AddressesCubit`, both built from the same repository. Nothing told
  /// this cubit when the other one changed, so an address added or made default
  /// in Settings simply never arrived here — the checkout kept the snapshot it
  /// took at construction, and the customer was offered a stale list (or worse,
  /// an address that had since been deleted).
  ///
  /// The same pattern `CartCubit` uses via `onCartChanged`: one writer, the
  /// other side folds the change in rather than keeping its own copy in sync.
  void onAddressesChanged(List<AddressModel> addresses) {
    final current = state.selectedAddress;
    final currentId = current?.id;
    // The checkout's selection is not the default flag: the customer may have
    // deliberately picked a different address for this order. So the id is
    // matched, and a default change alone must not move the selection.
    AddressModel? keep;
    for (final address in addresses) {
      if (address.id == currentId) {
        keep = address;
        break;
      }
    }
    // Gone from the list — deleted elsewhere, or the account changed. Fall back
    // to the default rather than keeping an address the server no longer serves.
    final selected = keep ?? _pickInitial(addresses);

    emit(
      state.copyWith(
        addresses: addresses,
        selectedAddress: selected,
        clearSelectedAddress: selected == null,
      ),
    );
    _autoSelectBranchForAddress(selected);
    if (selected?.id != currentId ||
        selected?.latitude != current?.latitude ||
        selected?.longitude != current?.longitude) {
      resolveZoneForSelectedAddress();
    }
  }

  /// First-time automatic branch: when checkout has no branch yet, the
  /// branch nearest the selected address wins. Once any branch is selected
  /// — manually, by GPS at startup, or as the remembered branch of the last
  /// purchase — this never overrides it; [BranchCubit.selectNearestBranchTo]
  /// re-checks that guard on its side too.
  void _autoSelectBranchForAddress(AddressModel? address) {
    final branches = branchCubit;
    if (branches == null || address == null) return;
    if ((branchId?.trim().isNotEmpty ?? false) ||
        branches.state.selected != null) {
      return;
    }
    unawaited(
      branches.selectNearestBranchTo(address.latitude, address.longitude),
    );
  }

  /// Prefers the default, else the first — the same choice `load` makes.
  static AddressModel? _pickInitial(List<AddressModel> addresses) {
    if (addresses.isEmpty) return null;
    return addresses.firstWhere(
      (address) => address.isDefault,
      orElse: () => addresses.first,
    );
  }

  void selectAddress(AddressModel address) {
    emit(state.copyWith(selectedAddress: address));
    _autoSelectBranchForAddress(address);
    resolveZoneForSelectedAddress();
  }

  /// Adds an address and answers `null` when the server took it, or the
  /// sentence the editor should show. The address form waits for this before
  /// closing, so a refused write cannot leave the customer on a checkout that
  /// never got their address.
  Future<String?> addAddress(AddressModel address) async {
    final identityGeneration = _customerIdentityGeneration;
    try {
      final change = await _addressBook
          .add(
            state.addresses,
            label: address.label,
            details: address.details,
            latitude: address.latitude,
            longitude: address.longitude,
          )
          .timeout(requestTimeout);
      if (isClosed || identityGeneration != _customerIdentityGeneration) {
        return null;
      }
      emit(
        state.copyWith(
          addresses: change.addresses,
          selectedAddress: change.saved,
        ),
      );
      _autoSelectBranchForAddress(change.saved);
      resolveZoneForSelectedAddress();
      return null;
    } on AddressBookFailure catch (failure, stackTrace) {
      if (identityGeneration != _customerIdentityGeneration) return null;
      _reportAddressFailure(failure, stackTrace);
      return failure.message;
    } on TimeoutException catch (error, stackTrace) {
      if (identityGeneration != _customerIdentityGeneration) return null;
      final failure = AddressBookFailure(
        AppCopy.addressSaveFailed,
        cause: error,
      );
      _reportAddressFailure(failure, stackTrace);
      return failure.message;
    }
  }

  Future<void> removeAddress(String id) async {
    final identityGeneration = _customerIdentityGeneration;
    try {
      final change = await _addressBook
          .remove(state.addresses, id)
          .timeout(requestTimeout);
      if (isClosed || identityGeneration != _customerIdentityGeneration) {
        return;
      }
      // The address being paid for may be the one just deleted: fall back to the
      // default, and clear the selection when the book is empty, or the
      // checkout would submit an address the server no longer has.
      final keep = state.selectedAddress;
      final selected = change.addresses.any((a) => a.id == keep?.id)
          ? keep
          : _pickInitial(change.addresses);
      emit(
        state.copyWith(
          addresses: change.addresses,
          selectedAddress: selected,
          clearSelectedAddress: selected == null,
        ),
      );
      resolveZoneForSelectedAddress();
    } on AddressBookFailure catch (failure, stackTrace) {
      if (identityGeneration != _customerIdentityGeneration) return;
      _reportAddressFailure(failure, stackTrace);
    } on TimeoutException catch (error, stackTrace) {
      if (identityGeneration != _customerIdentityGeneration) return;
      _reportAddressFailure(
        AddressBookFailure(AppCopy.addressDeleteFailed, cause: error),
        stackTrace,
      );
    }
  }

  Future<void> setDefaultAddress(String id) async {
    final identityGeneration = _customerIdentityGeneration;
    try {
      final change = await _addressBook
          .setDefault(state.addresses, id)
          .timeout(requestTimeout);
      if (isClosed || identityGeneration != _customerIdentityGeneration) {
        return;
      }
      // Only the flags change: the checkout's own selection is untouched.
      emit(state.copyWith(addresses: change.addresses));
    } on AddressBookFailure catch (failure, stackTrace) {
      if (identityGeneration != _customerIdentityGeneration) return;
      _reportAddressFailure(failure, stackTrace);
    } on TimeoutException catch (error, stackTrace) {
      if (identityGeneration != _customerIdentityGeneration) return;
      _reportAddressFailure(
        AddressBookFailure(AppCopy.addressSaveFailed, cause: error),
        stackTrace,
      );
    }
  }

  /// See [addAddress]: the editor awaits this answer before it closes.
  Future<String?> updateAddress(AddressModel address) async {
    final identityGeneration = _customerIdentityGeneration;
    try {
      final change = await _addressBook
          .update(state.addresses, address)
          .timeout(requestTimeout);
      if (isClosed || identityGeneration != _customerIdentityGeneration) {
        return null;
      }
      final selected = state.selectedAddress;
      emit(
        state.copyWith(
          addresses: change.addresses,
          // The address on screen can be the one just edited, and the server
          // owns the row now: show the saved copy, not the draft.
          selectedAddress:
              change.saved != null && selected?.id == change.saved!.id
              ? change.saved
              : selected,
        ),
      );
      resolveZoneForSelectedAddress();
      return null;
    } on AddressBookFailure catch (failure, stackTrace) {
      if (identityGeneration != _customerIdentityGeneration) return null;
      _reportAddressFailure(failure, stackTrace);
      return failure.message;
    } on TimeoutException catch (error, stackTrace) {
      if (identityGeneration != _customerIdentityGeneration) return null;
      final failure = AddressBookFailure(
        AppCopy.addressSaveFailed,
        cause: error,
      );
      _reportAddressFailure(failure, stackTrace);
      return failure.message;
    }
  }

  void _reportAddressFailure(
    AddressBookFailure failure,
    StackTrace stackTrace,
  ) {
    if (isClosed) return;
    emit(state.copyWith(error: failure.reason));
    addError(failure.cause, stackTrace);
  }

  /// Clears a consumed error so a later rebuild cannot resurface it.
  ///
  /// The failure was already shown once; keeping it would repeat the same
  /// message on every unrelated rebuild.
  void clearError() {
    if (state.error == null) return;
    emit(state.copyWith(clearError: true));
  }

  void selectPaymentMethod(PaymentMethodModel method) {
    if (_paymentSelectionLocked || !method.canStartNewPayment) return;
    // Tapping a payment option means a new payment through that option.
    // A saved card must be charged only when its own row was selected.
    emit(
      state.copyWith(
        selectedPaymentMethod: method,
        clearSelectedSavedCard: true,
      ),
    );
  }

  void lockPaymentSelectionForConfirmation() {
    _paymentSelectionLocked = true;
  }

  void releasePaymentSelectionConfirmation() {
    _paymentSelectionLocked = false;
  }

  /// Validates a coupon code against the server for the current [items].
  /// Returns false when the code is unknown, expired, below minimum spend, over
  /// a usage limit or outside the cart's scope.
  ///
  /// Coupon validation requires the current server cart revision and reads
  /// server-priced lines. The numeric discount comes from the response, never
  /// from a client recomputation, so the shown figure is the amount charged.
  Future<bool> applyCoupon(String code, {required List<CartItem> items}) async {
    final normalized = code.trim();
    if (normalized.isEmpty || isClosed) return false;
    var signature = _cartSignature(items);
    if (state.isApplyingCoupon &&
        _pendingCouponCode == normalized.toUpperCase() &&
        _pendingCouponCartSignature == signature) {
      return false;
    }
    final generation = ++_couponGeneration;
    _pendingCouponCode = normalized.toUpperCase();
    _pendingCouponCartSignature = signature;
    _latestCartSignature = signature;
    final branch = branchId?.trim() ?? '';
    emit(state.copyWith(isApplyingCoupon: true, clearCouponError: true));
    try {
      if (branch.isEmpty) {
        throw StateError('A branch must be selected before coupon validation.');
      }
      final cartCubit = _cartCubit;
      int? expectedCartRevision;
      if (cartCubit != null) {
        // Applying while a branch/resume read is in flight is a valid user
        // action. Wait for that read instead of treating its temporary null
        // revision as a failed coupon validation.
        if (_cartSnapshotPending) {
          await cartCubit.stream
              .firstWhere(
                (cart) =>
                    !cartCubit.isBranchChanging &&
                    !cartCubit.isRefreshingSnapshot &&
                    !cart.isLoading,
              )
              .timeout(requestTimeout);
          if (isClosed || generation != _couponGeneration) return false;
        }
        await cartCubit.flushServerSync().timeout(requestTimeout);
        if (isClosed || generation != _couponGeneration) return false;
        if (cartCubit.hasPendingServerChanges ||
            cartCubit.serverRevision == null ||
            cartCubit.branchId?.trim() != branch) {
          throw StateError(
            'Cart must be synchronized before coupon validation.',
          );
        }
        expectedCartRevision = cartCubit.serverRevision;
        items = cartCubit.state.items;
      }
      if (isClosed || generation != _couponGeneration) return false;
      signature = _cartSignature(items);
      _pendingCouponCartSignature = signature;
      _latestCartSignature = signature;
      final subtotal = items.fold<double>(0, (sum, item) => sum + item.total);
      final validated = await _coupons
          .validateForCart(
            code: normalized,
            subtotal: subtotal,
            branchId: branch,
            lines: _lines(items),
            expectedCartRevision: expectedCartRevision,
          )
          .timeout(requestTimeout);
      if (expectedCartRevision != null && validated.cartRevision == null) {
        throw StateError('Coupon validation did not return a cart revision.');
      }
      if (isClosed || generation != _couponGeneration) return false;
      // The cart changed while the server was answering: the approval is for a
      // cart the shopper no longer has, so it is not applied.
      if (_latestCartSignature != signature ||
          _cartSignature(_cartCubit?.state.items ?? items) != signature ||
          branchId?.trim() != branch) {
        throw StateError('Cart changed during coupon validation.');
      }
      if (expectedCartRevision != null &&
          (validated.cartRevision != expectedCartRevision ||
              cartCubit!.serverRevision != expectedCartRevision ||
              cartCubit.hasPendingServerChanges)) {
        throw StateError('Cart revision changed during coupon validation.');
      }
      if (expectedCartRevision != null) {
        cartCubit!.acceptServerRevision(expectedCartRevision);
      }
      final listedCoupon = state.availableCoupons
          .where(
            (coupon) => coupon.code.toUpperCase() == normalized.toUpperCase(),
          )
          .firstOrNull;
      final approved = ValidatedCoupon(
        coupon: listedCoupon ?? validated.coupon,
        discount: validated.discount,
        subtotal: validated.subtotal,
        cartRevision: validated.cartRevision,
        lines: validated.lines,
      );
      _appliedCartSignature = signature;

      // The approval lands first so the discount shows immediately; the
      // per-line explanation follows. Losing it must not lose the discount.
      emit(
        state.copyWith(
          appliedCoupon: approved,
          isApplyingCoupon: false,
          clearCouponError: true,
        ),
      );
      unawaited(
        _loadCouponBreakdown(
          generation: generation,
          signature: signature,
          code: normalized,
          branch: branch,
          subtotal: subtotal,
          items: items,
          approved: approved,
        ),
      );
      return true;
    } on CouponRejectedException catch (error) {
      if (isClosed || generation != _couponGeneration) return false;
      if (_latestCartSignature != signature ||
          _cartSignature(items) != signature) {
        emit(state.copyWith(couponError: AppCopy.couponCheckFailed));
        return false;
      }
      emit(state.copyWith(couponRejection: error));
      return false;
    } on PostgrestException catch (error, stackTrace) {
      if (isClosed || generation != _couponGeneration) return false;
      if (error.code == '40001' ||
          error.message.contains('cart_revision_conflict')) {
        await refreshCheckoutQuote(items, forceRetry: true);
        if (!isClosed && generation == _couponGeneration) {
          emit(state.copyWith(couponError: AppCopy.checkoutCartChanged));
        }
      } else {
        emit(state.copyWith(couponError: AppCopy.couponCheckFailed));
        addError(error, stackTrace);
      }
      return false;
    } catch (error, stackTrace) {
      if (isClosed || generation != _couponGeneration) return false;
      emit(state.copyWith(couponError: AppCopy.couponCheckFailed));
      addError(error, stackTrace);
      return false;
    } finally {
      if (!isClosed && generation == _couponGeneration) {
        _pendingCouponCode = null;
        _pendingCouponCartSignature = null;
        if (state.isApplyingCoupon) {
          emit(state.copyWith(isApplyingCoupon: false));
        }
      }
    }
  }

  /// Loads the optional explanation after approval has already been committed.
  /// A slow or failed breakdown cannot hold the coupon button busy or turn an
  /// approved discount into a failed apply operation.
  Future<void> _loadCouponBreakdown({
    required int generation,
    required String signature,
    required String code,
    required String branch,
    required double subtotal,
    required List<CartItem> items,
    required ValidatedCoupon approved,
  }) async {
    try {
      final breakdown = await _coupons
          .lineBreakdown(
            code: code,
            branchId: branch,
            subtotal: subtotal,
            lines: _lines(items),
          )
          .timeout(requestTimeout);
      if (isClosed ||
          generation != _couponGeneration ||
          _latestCartSignature != signature ||
          _cartSignature(items) != signature ||
          state.appliedCoupon?.coupon.code.toUpperCase() !=
              approved.coupon.code.toUpperCase()) {
        return;
      }
      emit(state.copyWith(appliedCoupon: approved.copyWithLines(breakdown)));
    } catch (error, stackTrace) {
      if (!isClosed && generation == _couponGeneration) {
        addError(error, stackTrace);
      }
    }
  }

  /// Reports the current device cart so a coupon approved for a different cart
  /// is dropped instead of shown. Safe to call on every cart emission.
  void onCartChanged(List<CartItem> items) {
    final signature = _cartSignature(items);
    _latestCartSignature = signature;
    if (state.isApplyingCoupon && _pendingCouponCartSignature != signature) {
      ++_couponGeneration;
      _pendingCouponCode = null;
      _pendingCouponCartSignature = null;
      emit(state.copyWith(isApplyingCoupon: false));
    }
    if (state.appliedCoupon != null && _appliedCartSignature != signature) {
      removeCoupon();
    }
  }

  void removeCoupon() {
    final hadAppliedCoupon = state.appliedCoupon != null;
    ++_couponGeneration;
    if (hadAppliedCoupon) {
      ++_quoteGeneration;
      _requestedQuoteSignature = null;
    }
    _pendingCouponCode = null;
    _pendingCouponCartSignature = null;
    _appliedCartSignature = null;
    emit(
      state.copyWith(
        clearCoupon: true,
        isApplyingCoupon: false,
        clearCouponError: true,
        // Clearing a rejected/typed code does not change quote inputs. Keep
        // the undiscounted server quote: no input listener would request it
        // again, so clearing it here used to disable payment indefinitely.
        clearCheckoutQuote: hadAppliedCoupon,
        quoteLoading: hadAppliedCoupon ? false : null,
        clearQuoteError: hadAppliedCoupon,
      ),
    );
  }

  /// Display the server quote when available; the fallback supports non-server
  /// previews only and is never allowed to submit a real order.
  double finalTotal(double subtotal) {
    final quote = state.checkoutQuote;
    if (quote != null && hasCurrentQuote(_cartCubit?.state.items ?? const [])) {
      return quote.grandTotal;
    }
    final discount = discountFor(subtotal);
    final total = subtotal - discount + state.payableDeliveryFee;
    return total < 0 ? 0 : total;
  }

  /// Discount amount alone (for breakdown rows).
  ///
  /// Only the server's approved amount for the exact [subtotal] is shown. A
  /// different subtotal means the approval no longer describes the cart, so
  /// nothing is shown rather than a client-side recomputation.
  double discountFor(double subtotal) {
    final applied = state.appliedCoupon;
    if (applied == null) return 0;
    if ((applied.subtotal - subtotal).abs() > 0.005) return 0;
    return applied.discount;
  }

  /// The amount loyalty points are earned on. `place_order()` uses the
  /// subtotal minus the coupon only, so delivery fee and tax are excluded.
  /// Uses the server quote when there is one, so both sides agree.
  double pointsBase(double subtotal) {
    final quote = state.checkoutQuote;
    if (quote != null) return quote.subtotal - quote.discountTotal;
    final base = subtotal - discountFor(subtotal);
    return base < 0 ? 0 : base;
  }

  /// Single source of truth for the payable breakdown.
  CheckoutSummary summary(double subtotal, [List<CartItem> items = const []]) {
    final quote = state.checkoutQuote;
    if (quote != null && hasCurrentQuote(items)) {
      return CheckoutSummary(
        subtotal: quote.subtotal,
        discount: quote.discountTotal,
        deliveryFee: quote.deliveryFee,
        tax: quote.taxTotal,
        productDiscount: quote.productDiscountTotal,
        total: quote.grandTotal,
        isAuthoritative:
            !state.demoModeAuthorized && _orders is CheckoutQuoteRepository,
      );
    }
    final discount = discountFor(subtotal);
    final total = subtotal - discount + state.payableDeliveryFee;
    return CheckoutSummary(
      subtotal: subtotal,
      discount: discount,
      deliveryFee: state.payableDeliveryFee,
      productDiscount: _productDiscountFor(items),
      total: total < 0 ? 0 : total,
      isAuthoritative: false,
    );
  }

  /// Identity of the cart a coupon approval belongs to: the branch plus every
  /// line's product/note/options and quantity. Any difference means a stored
  /// approval was for a different cart.
  String _quoteSignature(List<CartItem> items) =>
      '${branchId?.trim() ?? ''}|${_cartSignature(items)}|${state.fulfillment.value}|'
      '${_deliveryPricingSignature(state.selectedDeliveryZone)}|'
      '${state.selectedAddress?.id ?? ''}|'
      '${state.selectedAddress?.latitude ?? ''}|'
      '${state.selectedAddress?.longitude ?? ''}|'
      '${state.appliedCoupon?.coupon.code ?? ''}';

  String _deliveryPricingSignature(DeliveryZone? zone) => zone == null
      ? ''
      : '${zone.id}|${zone.deliveryFee}|${zone.minOrderAmount}|'
            '${zone.feeMethod.wireValue}|${zone.feePerKm ?? ''}|'
            '${zone.maxDeliveryFee ?? ''}|${zone.freeDeliveryOver ?? ''}|'
            '${zone.distanceKm ?? ''}';

  String _cartSignature(List<CartItem> items) {
    final buffer = StringBuffer(branchId?.trim() ?? '');
    // Database reads can reorder unchanged lines. Only line identity and
    // quantity affect this fence; presentation order must not cancel Apply.
    final canonicalItems = List<CartItem>.of(items)
      ..sort((a, b) => a.lineId.compareTo(b.lineId));
    for (final item in canonicalItems) {
      buffer
        ..write('|')
        ..write(item.lineId)
        ..write('x')
        ..write(item.quantity);
    }
    return buffer.toString();
  }

  /// Maps device cart lines to the price-free lines the server re-prices.
  ///
  /// The expansion itself — a bundle becomes its component lines, each scaled
  /// by the ordered quantity and carrying the bundle id — is the cart's rule,
  /// read from [serverLinesForItems], so an order is priced from the same lines
  /// the cart synced.
  List<PlaceOrderLine> _lines(List<CartItem> items) => [
    for (final line in serverLinesForItems(items))
      PlaceOrderLine(
        productId: line.productId,
        quantity: line.quantity,
        note: line.note,
        optionValueIds: line.optionValueIds,
        bundleId: line.bundleId,
      ),
  ];

  // Revision-only refreshes are safe. A different cart, fulfillment selection
  // or price breakdown needs a new confirmation, even at the same grand total.
  Object _confirmation(List<CartItem> items) {
    final quote = state.checkoutQuote;
    return (
      _quoteSignature(items),
      state.scheduledPickup,
      state.selectedPaymentMethod?.code,
      state.selectedSavedCard?.id,
      _subscriptionRunId,
      quote?.currencyCode,
      quote?.subtotal,
      quote?.discountTotal,
      quote?.productDiscountTotal,
      quote?.deliveryFee,
      quote?.taxTotal,
      quote?.grandTotal,
    );
  }

  /// Places the order on the server. Returns true only when the server
  /// persisted it; a failure never produces a receipt and never clears the
  /// cart. The device cart is the UI, but the invoice is the server's.
  ///
  /// Delivery requires a zone the branch serves and a saved address; the server
  /// re-validates both and snapshots the address from `customer_addresses`.
  /// Pickup is the default and is priced without a delivery fee.
  Future<bool> placeOrder({
    required List<CartItem> items,
    String? savedCardId,
  }) async {
    if (state.isPlacingOrder || _orderSubmissionInProgress) return false;
    final branch = branchId?.trim() ?? '';
    if (branch.isEmpty) {
      emit(state.copyWith(orderError: AppCopy.selectBranchBeforePaying));
      return false;
    }
    if (items.isEmpty) {
      emit(state.copyWith(orderError: AppCopy.cartEmpty));
      return false;
    }
    // Order creation requires an authenticated customer. The check depends on
    // the resolved user identity, not on whether Supabase has been initialised,
    // so a guest is rejected in production and in tests alike.
    if (_currentOrderUserId == null) {
      emit(state.copyWith(orderError: AppCopy.signIn));
      return false;
    }
    final identityGeneration = _customerIdentityGeneration;
    final confirmed = state.checkoutQuote == null ? null : _confirmation(items);
    // Re-read the server cart immediately before placing an order. A quote can
    // still match the app's cached revision after another session changes the
    // server cart, so checkout must refresh that revision before submission.
    if (!state.demoModeAuthorized &&
        _cartCubit != null &&
        _orders is CheckoutQuoteRepository) {
      _orderSubmissionInProgress = true;
      try {
        await refreshCheckoutQuote(items, forceRetry: true);
        if (isClosed || identityGeneration != _customerIdentityGeneration) {
          return false;
        }
        items = _cartCubit.state.items;
      } finally {
        if (identityGeneration == _customerIdentityGeneration) {
          _orderSubmissionInProgress = false;
        }
      }
    }
    if (identityGeneration != _customerIdentityGeneration) return false;
    final expectedQuote = state.checkoutQuote;
    final requiresServerQuote =
        !state.demoModeAuthorized && _orders is CheckoutQuoteRepository;
    if (requiresServerQuote &&
        !hasCurrentQuote(items, requireAuthoritative: true)) {
      emit(
        state.copyWith(
          orderError: state.quoteErrorReason ?? AppCopy.orderFailed,
        ),
      );
      return false;
    }
    if (_orders is CheckoutQuoteRepository &&
        expectedQuote?.cartRevision == null) {
      emit(state.copyWith(orderError: AppCopy.orderFailed));
      return false;
    }
    if (confirmed != null && confirmed != _confirmation(items)) {
      emit(state.copyWith(orderError: AppCopy.checkoutCartChanged));
      return false;
    }
    // A shopper who asked for delivery but got "unavailable" must explicitly
    // choose pickup before checkout can proceed, so the order is never silently
    // placed as a pickup they did not pick.
    if (state.deliveryBlocked) {
      emit(state.copyWith(orderError: AppCopy.deliveryChoosePickup));
      return false;
    }
    final isDelivery = state.fulfillment.isDelivery;
    final selectedZone = state.selectedDeliveryZone;
    if (isDelivery) {
      // The address has coordinates and no zone covers it. The server would
      // refuse this too; refusing here means the customer is told before they
      // reach a payment screen.
      if (state.addressOutOfZone) {
        emit(state.copyWith(orderError: AppCopy.deliveryOutOfZone));
        return false;
      }
      if (selectedZone == null) {
        emit(state.copyWith(orderError: AppCopy.deliveryZoneRequired));
        return false;
      }
      if (state.selectedAddress == null) {
        emit(state.copyWith(orderError: AppCopy.deliveryAddressRequired));
        return false;
      }
      if (expectedQuote != null &&
          expectedQuote.subtotal < state.minimumOrderAmount) {
        emit(state.copyWith(orderError: AppCopy.deliveryMinimumNotMet));
        return false;
      }
    }
    if (!isDelivery && !hasConfirmedPickupSchedule) {
      emit(state.copyWith(orderError: AppCopy.pickupScheduleRequired));
      return false;
    }

    final requestSignature = _orderRequestSignature(
      branchId: branch,
      items: items,
      fulfillmentType: state.fulfillment.value,
      deliveryZoneId: isDelivery ? selectedZone!.id : null,
      addressId: isDelivery ? state.selectedAddress!.id : null,
      savedCardId: state.selectedSavedCard?.id,
      paymentMethodCode:
          state.selectedPaymentMethod?.code?.trim().toLowerCase() ?? 'cash',
      couponCode: state.appliedCoupon?.coupon.code,
      scheduledPickupAt: state.scheduledPickup,
      subscriptionRunId: _subscriptionRunId,
    );
    _orderSubmissionInProgress = true;
    emit(
      state.copyWith(
        isPlacingOrder: true,
        clearLastOrder: true,
        clearOrderError: true,
        clearOrderWarning: true,
      ),
    );
    try {
      final idempotencyKey = await _orderAttemptFor(requestSignature)
          .timeout(requestTimeout);
      if (isClosed || identityGeneration != _customerIdentityGeneration) {
        return false;
      }
      if (requiresServerQuote &&
          (!hasCurrentQuote(items, requireAuthoritative: true) ||
              (confirmed != null &&
                  confirmed != _confirmation(_cartCubit!.state.items)))) {
        emit(
          state.copyWith(
            isPlacingOrder: false,
            orderError: AppCopy.checkoutCartChanged,
          ),
        );
        return false;
      }
      unawaited(
        _marketingEvents
            .record(
              eventType: 'checkout_started',
              branchId: branch,
              eventId: idempotencyKey,
              properties: {
                'item_count': items.length,
                'fulfillment_type': state.fulfillment.value,
                'cart_total': items.fold<double>(
                  0,
                  (sum, item) => sum + item.total,
                ),
              },
            )
            .timeout(requestTimeout)
            .catchError((Object error, StackTrace stackTrace) {
              if (!isClosed) addError(error, stackTrace);
            }),
      );
      final quoteAware = _orders;
      final orderArgs = (
        branchId: branch,
        lines: _lines(items),
        idempotencyKey: idempotencyKey,
        fulfillmentType: state.fulfillment.value,
        deliveryZoneId: isDelivery ? selectedZone!.id : null,
        addressId: isDelivery ? state.selectedAddress!.id : null,
        paymentMethodCode:
            state.selectedPaymentMethod?.code?.trim().toLowerCase() ?? 'cash',
        couponCode: state.appliedCoupon?.coupon.code,
      );
      final placed = quoteAware is CheckoutQuoteRepository
          ? await (quoteAware as CheckoutQuoteRepository)
                .placeOrderWithQuote(
                  branchId: orderArgs.branchId,
                  lines: orderArgs.lines,
                  idempotencyKey: orderArgs.idempotencyKey,
                  expectedTotal: expectedQuote!.grandTotal,
                  fulfillmentType: orderArgs.fulfillmentType,
                  deliveryZoneId: orderArgs.deliveryZoneId,
                  addressId: orderArgs.addressId,
                  couponCode: orderArgs.couponCode,
                  scheduledPickupAt: state.scheduledPickup,
                  subscriptionRunId: _subscriptionRunId,
                  expectedCartRevision: expectedQuote.cartRevision!,
                  paymentMethodCode: orderArgs.paymentMethodCode,
                )
                .timeout(requestTimeout)
          : await _orders
                .placeOrder(
                  branchId: orderArgs.branchId,
                  lines: orderArgs.lines,
                  idempotencyKey: orderArgs.idempotencyKey,
                  fulfillmentType: orderArgs.fulfillmentType,
                  deliveryZoneId: orderArgs.deliveryZoneId,
                  addressId: orderArgs.addressId,
                  couponCode: orderArgs.couponCode,
                )
                .timeout(requestTimeout);
      if (isClosed || identityGeneration != _customerIdentityGeneration) {
        return false;
      }
      final address = state.selectedAddress;
      final approvedCoupon = state.appliedCoupon;
      emit(
        state.copyWith(
          isPlacingOrder: false,
          clearOrderError: true,
          lastOrder: OrderModel(
            id: placed.orderNumber.isEmpty
                ? placed.orderId
                : placed.orderNumber,
            orderId: placed.orderId,
            date: placed.placedAt,
            items: items,
            total: placed.grandTotal,
            fulfillmentType: state.fulfillment.value,
            deliveryFee: placed.deliveryFee,
            deliveryZoneName: isDelivery ? selectedZone?.name : null,
            deliveryAddress: isDelivery && address != null
                ? '${address.label} - ${address.details}'
                : null,
            discountLines: approvedCoupon?.lines ?? const [],
            productDiscount: placed.productDiscountTotal,
            pointsEarned: placed.pointsEarned,
          ),
        ),
      );
      // The branch that just sold becomes the remembered default for the
      // next checkout and the next launch.
      unawaited(branchCubit?.rememberBranchById(orderArgs.branchId));
      _subscriptionRunId = null;
      // The server has the last word on the discount. If it granted less than
      // the approval the customer saw (the coupon expired, ran out of uses or
      // no longer fits the cart), the coupon is dropped and the difference is
      // reported: the invoice and the charge both use the server's total, so
      // the customer has to be told that the discount did not apply.
      if (approvedCoupon != null &&
          placed.discountTotal + 0.005 < approvedCoupon.discount) {
        emit(
          state.copyWith(
            clearCoupon: true,
            orderWarning: AppCopy.couponNotAppliedAtCheckout,
          ),
        );
      }
      return true;
    } catch (error, stackTrace) {
      if (isClosed || identityGeneration != _customerIdentityGeneration) {
        return false;
      }
      // Keep diagnostics, but show a customer-facing message rather than a raw
      // backend exception.
      emit(
        state.copyWith(
          isPlacingOrder: false,
          orderError: _customerFacingOrderError(error),
        ),
      );
      addError(error, stackTrace);
      return false;
    } finally {
      if (identityGeneration == _customerIdentityGeneration) {
        _orderSubmissionInProgress = false;
      }
    }
  }

  /// Creates a demo-only record through the existing server verification
  /// policy. The returned reference is not an order or payment identifier.
  Future<Map<String, dynamic>?> completeDemoCheckout({
    required List<CartItem> items,
    required String paymentMethodCode,
  }) async {
    if (state.isPlacingOrder || _orderSubmissionInProgress) return null;
    if (!state.demoModeAuthorized ||
        !const {'demo_cash', 'demo_sandbox'}.contains(paymentMethodCode) ||
        state.selectedPaymentMethod?.code != paymentMethodCode) {
      emit(state.copyWith(orderError: AppCopy.orderFailed));
      return null;
    }
    final identityGeneration = _customerIdentityGeneration;
    final customerId = _currentOrderUserId;
    final branch = branchId?.trim() ?? '';
    final quote = state.checkoutQuote;
    if (branch.isEmpty || items.isEmpty || customerId == null) {
      emit(
        state.copyWith(
          orderError: branch.isEmpty
              ? AppCopy.selectBranchBeforePaying
              : AppCopy.signIn,
        ),
      );
      return null;
    }
    if (quote == null || !hasCurrentQuote(items)) {
      emit(state.copyWith(orderError: AppCopy.checkoutCartChanged));
      return null;
    }
    if (state.deliveryBlocked || state.addressOutOfZone) {
      emit(
        state.copyWith(
          orderError: state.addressOutOfZone
              ? AppCopy.deliveryOutOfZone
              : AppCopy.deliveryChoosePickup,
        ),
      );
      return null;
    }
    if (!hasConfirmedPickupSchedule) {
      emit(state.copyWith(orderError: AppCopy.pickupScheduleRequired));
      return null;
    }
    if (state.fulfillment.isDelivery &&
        (state.selectedDeliveryZone == null || state.selectedAddress == null)) {
      emit(
        state.copyWith(
          orderError: state.selectedAddress == null
              ? AppCopy.deliveryAddressRequired
              : AppCopy.deliveryZoneRequired,
        ),
      );
      return null;
    }

    final requestSignature = jsonEncode([
      _orderRequestSignature(
        branchId: branch,
        items: items,
        fulfillmentType: state.fulfillment.value,
        deliveryZoneId: state.fulfillment.isDelivery
            ? state.selectedDeliveryZone!.id
            : null,
        addressId: state.fulfillment.isDelivery
            ? state.selectedAddress!.id
            : null,
        savedCardId: null,
        paymentMethodCode:
            state.selectedPaymentMethod?.code?.trim().toLowerCase() ?? 'card',
        couponCode: null,
        subscriptionRunId: null,
        scheduledPickupAt: null,
      ),
      paymentMethodCode,
    ]);
    if (_pendingDemoSignature != requestSignature ||
        _pendingDemoIdempotencyKey == null) {
      _pendingDemoSignature = requestSignature;
      _pendingDemoIdempotencyKey = IdempotencyKey.create();
    }
    _orderSubmissionInProgress = true;
    emit(
      state.copyWith(
        isPlacingOrder: true,
        clearOrderError: true,
        clearOrderWarning: true,
      ),
    );
    try {
      if (!await _isCurrentDemoCustomerAuthorized().timeout(requestTimeout)) {
        throw StateError('Demo Mode authorization is unavailable.');
      }
      if (identityGeneration != _customerIdentityGeneration) return null;
      final response = await _demoMode
          .createWorkflow(
            workflowType: 'checkout',
            idempotencyKey: _pendingDemoIdempotencyKey!,
            payload: {
              'branch_id': branch,
              'fulfillment_type': state.fulfillment.value,
              'payment_method': paymentMethodCode == 'demo_cash'
                  ? 'cash_on_delivery'
                  : 'sandbox_online',
              'items': [
                for (final line in _lines(items))
                  {'product_id': line.productId, 'quantity': line.quantity},
              ],
              'display_total': quote.grandTotal,
              if (state.fulfillment.isDelivery)
                'address_id': state.selectedAddress!.id,
              if (state.fulfillment.isDelivery)
                'delivery_zone_id': state.selectedDeliveryZone!.id,
              if (state.scheduledPickup != null)
                'scheduled_pickup_at': state.scheduledPickup!
                    .toUtc()
                    .toIso8601String(),
            },
          )
          .timeout(requestTimeout);
      if (isClosed || identityGeneration != _customerIdentityGeneration) {
        return null;
      }
      if (!isClosed) {
        emit(state.copyWith(isPlacingOrder: false, clearOrderError: true));
      }
      _pendingDemoSignature = null;
      _pendingDemoIdempotencyKey = null;
      return response;
    } catch (error, stackTrace) {
      if (!isClosed && identityGeneration == _customerIdentityGeneration) {
        emit(
          state.copyWith(
            isPlacingOrder: false,
            orderError: _customerFacingOrderError(error),
          ),
        );
        addError(error, stackTrace);
      }
      return null;
    } finally {
      if (identityGeneration == _customerIdentityGeneration) {
        _orderSubmissionInProgress = false;
      }
    }
  }

  /// Builds the server-validated data needed to start a card payment without
  /// placing an order. Moyasar returns a captured payment first; the server
  /// then commits this draft as an order in the same transaction that records
  /// the verified payment.
  Future<Map<String, dynamic>> createMoyasarCheckoutDraft(
    List<CartItem> items,
  ) async {
    final identityGeneration = _customerIdentityGeneration;
    final customerId = _currentOrderUserId;
    if (customerId == null) throw StateError('Checkout is not ready.');
    final confirmed = _confirmation(items);
    // Refresh the server cart snapshot before every online attempt. Checkout
    // may stay open while another cart sync advances the server revision, so a
    // locally current quote can still be stale when payment is prepared.
    if (_cartCubit != null && _orders is CheckoutQuoteRepository) {
      await refreshCheckoutQuote(items, forceRetry: true);
      if (isClosed || identityGeneration != _customerIdentityGeneration) {
        throw StateError('Checkout customer changed.');
      }
      items = _cartCubit.state.items;
    }
    final paymentMethod = state.selectedPaymentMethod;
    if (paymentMethod == null ||
        !paymentMethod.isOnline ||
        !paymentMethod.isAvailableOnThisDevice ||
        (paymentMethod.requiresSavedCard && state.selectedSavedCard == null)) {
      throw StateError('The selected payment method is unavailable.');
    }
    final branch = branchId?.trim() ?? '';
    final quote = state.checkoutQuote;
    if (branch.isEmpty || items.isEmpty) {
      throw StateError('Checkout is not ready.');
    }
    if (_orders is! CheckoutQuoteRepository ||
        quote == null ||
        !hasCurrentQuote(items, requireAuthoritative: true)) {
      throw StateError('A server checkout quote is required.');
    }
    if (confirmed != _confirmation(items)) {
      emit(state.copyWith(orderError: AppCopy.checkoutCartChanged));
      throw StateError('Review the changed checkout quote.');
    }
    if (state.deliveryBlocked ||
        state.addressOutOfZone ||
        state.isResolvingZone) {
      throw StateError('Delivery selection is not valid.');
    }
    if (state.fulfillment.isDelivery &&
        (state.selectedDeliveryZone == null || state.selectedAddress == null)) {
      throw StateError('Delivery address is required.');
    }
    if (state.pickupScheduleSelected && state.scheduledPickup == null) {
      throw StateError('Pickup time is required.');
    }
    if (!hasConfirmedPickupSchedule) {
      throw StateError('Pickup time must be confirmed by the server.');
    }
    final signature = _orderRequestSignature(
      branchId: branch,
      items: items,
      fulfillmentType: state.fulfillment.value,
      deliveryZoneId: state.fulfillment.isDelivery
          ? state.selectedDeliveryZone!.id
          : null,
      addressId: state.fulfillment.isDelivery
          ? state.selectedAddress!.id
          : null,
      savedCardId: null,
      paymentMethodCode:
          state.selectedPaymentMethod?.code?.trim().toLowerCase() ?? 'card',
      couponCode: state.appliedCoupon?.coupon.code,
      subscriptionRunId: _subscriptionRunId,
      scheduledPickupAt: state.scheduledPickup,
    );
    final idempotencyKey = await _orderAttemptFor(signature)
        .timeout(requestTimeout);
    if (isClosed || identityGeneration != _customerIdentityGeneration) {
      throw StateError('Checkout customer changed.');
    }
    if (confirmed != _confirmation(_cartCubit!.state.items) ||
        !hasCurrentQuote(items, requireAuthoritative: true)) {
      emit(state.copyWith(orderError: AppCopy.checkoutCartChanged));
      throw StateError('Checkout changed during payment preparation.');
    }
    _checkoutDraftIdentity = customerId;
    return <String, dynamic>{
      'branch_id': branch,
      'lines': _lines(items).map((line) => line.toJson()).toList(),
      'idempotency_key': idempotencyKey,
      'fulfillment_type': state.fulfillment.value,
      'payment_method_code':
          state.selectedPaymentMethod?.code?.trim().toLowerCase() ?? 'card',
      'expected_total': quote.grandTotal,
      'expected_currency': quote.currencyCode,
      if (quote.cartRevision != null) 'cart_revision': quote.cartRevision,
      if (state.fulfillment.isDelivery)
        'delivery_zone_id': state.selectedDeliveryZone!.id,
      if (state.fulfillment.isDelivery) 'address_id': state.selectedAddress!.id,
      if (state.appliedCoupon != null)
        'coupon_code': state.appliedCoupon!.coupon.code,
      if (state.scheduledPickup != null)
        'scheduled_pickup_at': state.scheduledPickup!.toUtc().toIso8601String(),
      if (_subscriptionRunId != null) 'subscription_run_id': _subscriptionRunId,
    };
  }

  /// Installs the order returned by the payment verifier so receipt and
  /// checkout screens only see it after the server has captured the payment.
  void acceptVerifiedMoyasarOrder({
    required Map<String, dynamic> order,
    required List<CartItem> items,
  }) {
    if (_checkoutDraftIdentity == null ||
        _checkoutDraftIdentity != _currentOrderUserId) {
      throw StateError('Payment belongs to a different checkout customer.');
    }
    final placed = PlacedOrder(
      orderId: order['order_id']?.toString() ?? '',
      orderNumber: order['order_number']?.toString() ?? '',
      subtotal: _number(order['subtotal']),
      discountTotal: _number(order['discount_total']),
      deliveryFee: _number(order['delivery_fee']),
      taxTotal: _number(order['tax_total']),
      grandTotal: _number(order['grand_total']),
      pointsEarned: (order['points_earned'] as num?)?.toInt() ?? 0,
      placedAt:
          DateTime.tryParse(order['placed_at']?.toString() ?? '') ??
          DateTime.now(),
      productDiscountTotal: _number(order['product_discount_total']),
    );
    if (placed.orderId.isEmpty || placed.orderNumber.isEmpty) {
      throw StateError('The paid order could not be confirmed by the server.');
    }
    emit(
      state.copyWith(
        lastOrder: OrderModel(
          id: placed.orderNumber,
          orderId: placed.orderId,
          date: placed.placedAt,
          items: items,
          total: placed.grandTotal,
          fulfillmentType: state.fulfillment.value,
          deliveryFee: placed.deliveryFee,
          deliveryZoneName: state.fulfillment.isDelivery
              ? state.selectedDeliveryZone?.name
              : null,
          deliveryAddress:
              state.fulfillment.isDelivery && state.selectedAddress != null
              ? '${state.selectedAddress!.label} - ${state.selectedAddress!.details}'
              : null,
          discountLines: state.appliedCoupon?.lines ?? const [],
          productDiscount: placed.productDiscountTotal,
          pointsEarned: placed.pointsEarned,
        ),
        clearOrderError: true,
      ),
    );
    // Same rule as the direct placement path: the selling branch is the
    // remembered default from here on.
    unawaited(branchCubit?.rememberBranchById(branchId));
    _subscriptionRunId = null;
    _checkoutDraftIdentity = null;
  }

  double _number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '') ?? 0;

  /// Maps backend/technical failures to a customer-facing message while the
  /// original error is still reported through [addError] for diagnostics.
  AppCopy _customerFacingOrderError(Object error) {
    if (error is TimeoutException) return AppCopy.checkoutRequestTimedOut;
    final text = error.toString().toLowerCase();
    if (text.contains('checkout_payment_pending')) {
      return AppCopy.paymentRecoveryPending;
    }
    if (text.contains('coupon capacity reserved')) {
      return AppCopy.couponCheckFailed;
    }
    if (text.contains('valid contact phone required') ||
        text.contains('contact phone required')) {
      return AppCopy.demoContactPhoneRequired;
    }
    if (text.contains('verified phone required') ||
        text.contains('phone verification required')) {
      return AppCopy.checkoutPhoneUnverified;
    }
    if (text.contains('cart_revision_conflict') ||
        text.contains('checkout_quote_mismatch')) {
      return AppCopy.checkoutCartChanged;
    }
    if (text.contains('not authenticated') ||
        text.contains('jwt') ||
        text.contains('sign in')) {
      return AppCopy.signIn;
    }
    if (text.contains('delivery') || text.contains('zone')) {
      return AppCopy.deliveryUnavailable;
    }
    return AppCopy.orderFailed;
  }

  String? get _currentOrderUserId =>
      currentUserIdProvider?.call() ??
      (SupabaseService.isReady
          ? SupabaseService.client.auth.currentUser?.id
          : null);

  Future<bool> _isCurrentDemoCustomerAuthorized() async {
    final customerId = _currentOrderUserId;
    if (customerId == null || SupabaseService.isPreviewMode) return false;
    if (SupabaseService.isReady &&
        SupabaseService.client.auth.currentUser?.id != customerId) {
      return false;
    }
    return _demoMode.isCurrentCustomerAuthorized();
  }

  /// Ends the current checkout attempt so the next purchase is keyed anew.
  ///
  /// The key cannot be retired when [placeOrder] returns true: that only means
  /// the order row exists, while payment still has to succeed. A customer who
  /// abandons the card form retaps the same button with the same cart, and a
  /// fresh key there would make the server accept a second unpaid order. Call
  /// this once the attempt is genuinely over, after the payment or the cash
  /// confirmation.
  Future<void> settleOrderAttempt() async {
    _pendingOrderSignature = null;
    _pendingOrderIdempotencyKey = null;
    // A stored card is an explicit choice for one checkout only. Never carry
    // it into the next purchase after a completed payment.
    if (!isClosed) emit(state.copyWith(clearSelectedSavedCard: true));
    final userId = _currentOrderUserId;
    if (userId != null) {
      try {
        await SharedPref.setValue(
          key: _orderAttemptStorageKey(userId),
          value: '',
        ).timeout(requestTimeout);
      } catch (error, stackTrace) {
        // The order is already confirmed. A local cleanup failure must not
        // keep the customer on the checkout spinner or hide their receipt.
        if (!isClosed) addError(error, stackTrace);
      }
    }
  }

  String _orderAttemptStorageKey(String userId) =>
      'pending_order_attempt_$userId';

  Future<String> _orderAttemptFor(String requestSignature) async {
    final userId = _currentOrderUserId;
    if (userId != _loadedAttemptUserId) {
      _pendingOrderSignature = null;
      _pendingOrderIdempotencyKey = null;
    }
    if (userId != null && _loadedAttemptUserId != userId) {
      final stored = await SharedPref.getValue(
        key: _orderAttemptStorageKey(userId),
      ).timeout(requestTimeout);
      _loadedAttemptUserId = userId;
      if (stored != null && stored.isNotEmpty) {
        try {
          final attempt = jsonDecode(stored) as Map<String, dynamic>;
          if (attempt['signature'] == requestSignature &&
              attempt['key'] is String &&
              (attempt['key'] as String).isNotEmpty) {
            _pendingOrderSignature = requestSignature;
            _pendingOrderIdempotencyKey = attempt['key'] as String;
          }
        } on FormatException {
          // A malformed local record is ignored and replaced with a new key.
        } on TypeError {
          // A malformed local record is ignored and replaced with a new key.
        }
      }
    }

    if (_pendingOrderSignature != requestSignature ||
        _pendingOrderIdempotencyKey == null) {
      _pendingOrderSignature = requestSignature;
      _pendingOrderIdempotencyKey = IdempotencyKey.create();
    }
    final key = _pendingOrderIdempotencyKey!;
    if (userId != null) {
      await SharedPref.setValue(
        key: _orderAttemptStorageKey(userId),
        value: jsonEncode({'signature': requestSignature, 'key': key}),
      ).timeout(requestTimeout);
    }
    return key;
  }

  String _orderRequestSignature({
    required String branchId,
    required List<CartItem> items,
    required String fulfillmentType,
    required String? deliveryZoneId,
    required String? addressId,
    required String? savedCardId,
    String? paymentMethodCode,
    required String? couponCode,
    String? subscriptionRunId,
    DateTime? scheduledPickupAt,
  }) {
    final canonical = jsonEncode([
      branchId,
      fulfillmentType,
      deliveryZoneId,
      addressId,
      savedCardId,
      paymentMethodCode?.trim().toLowerCase(),
      couponCode?.trim().toUpperCase(),
      subscriptionRunId,
      scheduledPickupAt?.toUtc().toIso8601String(),
      for (final item in items)
        [
          item.product.id,
          item.quantity,
          item.note,
          [...item.optionValueIds]..sort(),
          item.bundleId,
        ],
    ]);
    // Persist only a compact fingerprint, not cart notes or address identifiers.
    final mask = BigInt.parse('18446744073709551615');
    final prime = BigInt.parse('1099511628211');
    var hash = BigInt.parse('14695981039346656037');
    for (final unit in canonical.codeUnits) {
      hash = ((hash ^ BigInt.from(unit)) * prime) & mask;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }
}
