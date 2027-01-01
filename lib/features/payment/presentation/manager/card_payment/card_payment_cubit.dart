import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/core/locale/app_copy.dart';
import 'package:new_coffee/core/observability/safe_diagnostics.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_payment_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthChangeEvent, AuthState;

import 'card_payment_state.dart';

class CardPaymentCubit extends Cubit<CardPaymentState> {
  CardPaymentCubit({
    required this.repository,
    this.requestTimeout = const Duration(seconds: 20),
    this.customerIdProvider,
  }) : super(const CardPaymentState()) {
    _customerIdentity = _currentCustomerId;
    if (customerIdProvider == null && SupabaseService.isReady) {
      _authSubscription = SupabaseService.client.auth.onAuthStateChange.listen(
        _onAuthStateChanged,
      );
    }
  }

  final PaymentRepository repository;
  final Duration requestTimeout;
  final String? Function()? customerIdProvider;
  StreamSubscription<AuthState>? _authSubscription;
  String? _customerIdentity;

  String? get _currentCustomerId =>
      customerIdProvider?.call() ??
      (SupabaseService.isReady
          ? SupabaseService.client.auth.currentUser?.id
          : null);

  @override
  Future<void> close() async {
    ++_attempt;
    await _authSubscription?.cancel();
    _authSubscription = null;
    await super.close();
  }

  @visibleForTesting
  bool applyCustomerIdentityTransition(String? identity) {
    if (identity == _customerIdentity) return false;
    _customerIdentity = identity;
    ++_attempt;
    _chargeStarted = false;
    _orderId = null;
    _subscriptionId = null;
    _expectedTotal = null;
    _expectedCurrency = null;
    _savedCardId = null;
    _checkoutDraft = null;
    _checkoutDraftKey = null;
    if (!isClosed) emit(const CardPaymentState());
    return true;
  }

  void _onAuthStateChanged(AuthState auth) {
    if (auth.event != AuthChangeEvent.signedIn &&
        auth.event != AuthChangeEvent.passwordRecovery &&
        auth.event != AuthChangeEvent.signedOut) {
      return;
    }
    applyCustomerIdentityTransition(auth.session?.user.id);
  }

  /// The order or subscription being paid. Set once it has been created.
  String? _orderId;
  String? _subscriptionId;
  double? _expectedTotal;
  String? _expectedCurrency;

  /// When set, [chargeSavedCard] charges this card instead of asking the
  /// customer for a number again.
  String? _savedCardId;
  Map<String, dynamic>? _checkoutDraft;
  String? _checkoutDraftKey;

  /// Guards a second charge while one is already on its way, whichever of the
  /// two entry points asked for it.
  bool _chargeStarted = false;
  int _attempt = 0;

  Future<CardPaymentState?> prepareForSubmission() async {
    if (isClosed || state.status != CardPaymentStatus.initial) return null;
    final attempt = _attempt;
    await prepareMoyasarPayment();
    if (isClosed ||
        attempt != _attempt ||
        state.status != CardPaymentStatus.chargeCreated) {
      return null;
    }
    return state;
  }

  /// Binds the cubit to an order/subscription and, optionally, a saved card to
  /// charge.
  ///
  /// [reset] clears the state of a previous attempt. It is false when the
  /// charge for this very order already exists (the saved-card flow creates
  /// the charge before the payment page is opened), so the page keeps the
  /// charge id and the redirect URL it has to follow.
  void start({
    String? orderId,
    String? subscriptionId,
    double? expectedTotal,
    String? expectedCurrency,
    String? savedCardId,
    Map<String, dynamic>? checkoutDraft,
    bool reset = true,
  }) {
    if (reset) {
      _attempt++;
      _chargeStarted = false;
    }
    _orderId = orderId;
    _subscriptionId = subscriptionId;
    _expectedTotal = expectedTotal;
    _expectedCurrency = expectedCurrency;
    _savedCardId = savedCardId;
    _checkoutDraft = checkoutDraft;
    _checkoutDraftKey = checkoutDraft?['idempotency_key']?.toString();
    if (reset && !isClosed) {
      emit(const CardPaymentState());
    }
  }

  /// Whether a charge created before the payment page opened belongs to this
  /// exact saved-card checkout. The app-wide cubit can still hold a charge
  /// from an earlier order, so status and charge ID alone are not sufficient.
  bool hasChargeCreatedFor({
    required String? orderId,
    required String? subscriptionId,
    required String? savedCardId,
    required String? checkoutKey,
  }) {
    return state.status == CardPaymentStatus.chargeCreated &&
        (state.chargeId ?? '').isNotEmpty &&
        _orderId == orderId &&
        _subscriptionId == subscriptionId &&
        _savedCardId == savedCardId &&
        _checkoutDraftKey == checkoutKey;
  }

  /// Prices the payment on Supabase before the Moyasar SDK opens its form.
  /// The returned ID is also sent as Moyasar's `givenID`, binding verification
  /// to this user-owned order and preventing a client supplied price from
  /// being accepted as proof of payment.
  Future<void> prepareMoyasarPayment() async {
    if (!MoyasarCheckoutConfig.isConfigured ||
        state.isBusy ||
        state.status == CardPaymentStatus.paymentSucceeded) {
      return;
    }
    final repository = this.repository;
    if (repository is! MoyasarPaymentOperations) {
      emit(
        state.copyWith(
          status: CardPaymentStatus.paymentFailed,
          errorMessage: AppCopy.paymentPreparationUnavailable,
        ),
      );
      return;
    }
    final moyasarRepository = repository as MoyasarPaymentOperations;
    final attempt = _attempt;
    emit(
      state.copyWith(
        status: CardPaymentStatus.creatingCharge,
        clearError: true,
        clearChargeId: true,
        clearTransactionUrl: true,
      ),
    );
    try {
      final intent = await moyasarRepository
          .preparePayment(
            orderId: _orderId,
            subscriptionId: _subscriptionId,
            expectedTotal: _expectedTotal,
            expectedCurrency: _expectedCurrency,
            checkoutDraft: _checkoutDraft,
          )
          .timeout(requestTimeout);
      if (isClosed || attempt != _attempt) return;
      if (intent.paymentId.trim().isEmpty ||
          intent.amount < 100 ||
          !RegExp(r'^[A-Z]{3}$').hasMatch(intent.currency)) {
        throw StateError('Invalid payment intent');
      }
      if (intent.verificationOnly) {
        emit(
          CardPaymentState(
            status: CardPaymentStatus.creatingCharge,
            chargeId: intent.paymentId,
          ),
        );
        await verifyCharge();
        return;
      }
      emit(
        state.copyWith(
          status: CardPaymentStatus.chargeCreated,
          chargeId: intent.paymentId,
          paymentAmountMinor: intent.amount,
          paymentCurrency: intent.currency,
        ),
      );
      // A reserved intent is not proof that the provider ever received a
      // payment request. Reopen the provider form with the same server-minted
      // givenID so Moyasar's idempotency protects retries after a cancelled or
      // interrupted attempt. Verification still runs after provider submission.
    } catch (error) {
      if (isClosed || attempt != _attempt) return;
      SafeDiagnostics.recordFailure(operation: 'payment.prepare', error: error);
      emit(
        state.copyWith(
          status: CardPaymentStatus.paymentFailed,
          errorMessage: AppCopy.paymentPreparationUnavailable,
        ),
      );
    }
  }

  void onCardValidInput(bool isValid) {
    if (state.isBusy || state.status == CardPaymentStatus.paymentSucceeded) {
      return;
    }
    if (isValid) {
      if (state.status != CardPaymentStatus.cardInputValid) {
        emit(
          state.copyWith(
            status: CardPaymentStatus.cardInputValid,
            clearError: true,
          ),
        );
      }
    } else {
      if (state.status != CardPaymentStatus.cardInputInvalid) {
        emit(
          state.copyWith(
            status: CardPaymentStatus.cardInputInvalid,
            clearError: true,
          ),
        );
      }
    }
  }

  /// Charges the saved card [start] named, without the hosted form.
  ///
  /// The server mints a single-use token from the card id, so no card number
  /// crosses the client a second time.
  Future<void> chargeSavedCard() async {
    final savedCardId = _savedCardId;
    if (savedCardId == null || savedCardId.isEmpty) return;
    final paymentRepository = repository;
    if (paymentRepository is! MoyasarPaymentOperations ||
        !MoyasarCheckoutConfig.isConfigured) {
      emit(
        state.copyWith(
          status: CardPaymentStatus.paymentFailed,
          errorMessage: AppCopy.paymentRetryLater,
        ),
      );
      return;
    }
    await _createMoyasarSavedCardCharge(savedCardId);
  }

  Future<void> _createMoyasarSavedCardCharge(String savedCardId) async {
    final attempt = _attempt;
    if (_chargeStarted ||
        state.isBusy ||
        state.status == CardPaymentStatus.paymentSucceeded) {
      return;
    }
    final orderId = _orderId;
    final subscriptionId = _subscriptionId;
    if ((orderId == null || orderId.isEmpty) &&
        (subscriptionId == null || subscriptionId.isEmpty) &&
        _checkoutDraft == null) {
      return;
    }
    _chargeStarted = true;
    emit(
      state.copyWith(
        status: CardPaymentStatus.creatingCharge,
        clearError: true,
      ),
    );
    try {
      final result = await (repository as MoyasarPaymentOperations)
          .createSavedCardCharge(
            orderId: orderId,
            subscriptionId: subscriptionId,
            expectedTotal: _expectedTotal,
            expectedCurrency: _expectedCurrency,
            checkoutDraft: _checkoutDraft,
            savedCardId: savedCardId,
          )
          .timeout(requestTimeout);
      if (isClosed || attempt != _attempt) return;
      if (result.chargeId.trim().isEmpty) {
        throw StateError('Missing saved-card payment reference');
      }
      emit(
        state.copyWith(
          status: CardPaymentStatus.chargeCreated,
          chargeId: result.chargeId,
          transactionUrl: result.transactionUrl,
        ),
      );
    } catch (_) {
      if (isClosed || attempt != _attempt) return;
      emit(
        state.copyWith(
          status: CardPaymentStatus.paymentFailed,
          errorMessage: AppCopy.paymentRetryLater,
        ),
      );
    } finally {
      if (attempt == _attempt) _chargeStarted = false;
    }
  }

  /// Verifies the charge after the customer came back from the bank.
  ///
  /// Null means there was nothing to verify: no charge, or this cubit was
  /// closed while the check was running.
  Future<PaymentOutcome?> verifyCharge({String? providerFailureMessage}) async {
    if (state.status == CardPaymentStatus.paymentSucceeded) {
      return PaymentOutcome.succeeded;
    }
    final attempt = _attempt;
    final id = state.chargeId;
    if (id == null ||
        id.isEmpty ||
        state.status == CardPaymentStatus.verifying) {
      return null;
    }

    emit(state.copyWith(status: CardPaymentStatus.verifying, clearError: true));

    try {
      final result = await repository.verifyCharge(id).timeout(requestTimeout);
      if (isClosed || attempt != _attempt || state.chargeId != id) return null;

      if (result.chargeId != id) {
        throw StateError('Verification returned another payment');
      }
      if (result.verified &&
          result.orderPaymentStatus == 'paid' &&
          const {'paid', 'captured'}.contains(result.status.toLowerCase())) {
        final draft = _checkoutDraft;
        if (draft != null) {
          final order = result.finalizedOrder;
          if (order == null ||
              (order['order_id'] ?? '').toString().trim().isEmpty ||
              (order['order_number'] ?? '').toString().trim().isEmpty ||
              order['payment_status'] != 'paid' ||
              (order['currency_code'] != null &&
                  order['currency_code'] != draft['expected_currency']) ||
              order['grand_total'] is! num ||
              order['grand_total'] != draft['expected_total']) {
            throw StateError(
              'Paid checkout does not match the confirmed order',
            );
          }
        }
        emit(
          state.copyWith(
            status: CardPaymentStatus.paymentSucceeded,
            savedCardStatus: result.savedCardStatus,
            finalizedOrder: result.finalizedOrder,
          ),
        );
        return PaymentOutcome.succeeded;
      } else if (result.orderPaymentStatus == 'pending') {
        emit(
          state.copyWith(
            status: CardPaymentStatus.paymentPending,
            transactionUrl: result.transactionUrl,
            clearTransactionUrl: result.transactionUrl == null,
          ),
        );
        return PaymentOutcome.pending;
      } else {
        emit(
          state.copyWith(
            status: CardPaymentStatus.paymentFailed,
            // A redirect may supply a display hint, never payment authority.
            // Only translate the exact known reason after server verification
            // has confirmed failure; never echo arbitrary provider text.
            errorMessage:
                providerFailureMessage?.trim().toUpperCase() ==
                    'DECLINED: INVALID CARD OR NOT FOUND'
                ? MoyasarCheckoutConfig.mode == 'sandbox'
                      ? AppCopy.paymentSandboxCardNotRecognized
                      : AppCopy.paymentCardNotRecognized
                : AppCopy.paymentNotCompleted,
          ),
        );
        return PaymentOutcome.failed;
      }
    } catch (_) {
      if (isClosed || attempt != _attempt || state.chargeId != id) return null;
      emit(
        state.copyWith(
          status: CardPaymentStatus.paymentPending,
          errorMessage: AppCopy.paymentVerificationFailed,
        ),
      );
      return PaymentOutcome.pending;
    }
  }
}
