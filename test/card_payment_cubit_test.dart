import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_copy.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_payment_repository.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_cubit.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_state.dart';

class _Payments implements PaymentRepository, MoyasarPaymentOperations {
  int prepareCalls = 0;
  int savedCardCalls = 0;
  int verifyCalls = 0;
  double? displayedTotal;
  String? displayedCurrency;
  String? savedCardId;
  MoyasarPaymentIntent preparedIntent = const MoyasarPaymentIntent(
    paymentId: 'pay_123',
    amount: 1045,
    currency: 'SAR',
    description: 'Order',
  );
  final List<String?> preparedMethods = [];
  PaymentVerificationResult verification = const PaymentVerificationResult(
    chargeId: 'pay_123',
    status: 'paid',
    verified: true,
    orderPaymentStatus: 'paid',
  );
  Completer<MoyasarPaymentIntent>? prepareGate;
  Completer<PaymentChargeResult>? savedCardGate;
  Completer<PaymentVerificationResult>? verificationGate;

  @override
  Future<MoyasarPaymentIntent> preparePayment({
    String? orderId,
    String? subscriptionId,
    double? expectedTotal,
    String? expectedCurrency,
    Map<String, dynamic>? checkoutDraft,
  }) async {
    prepareCalls++;
    displayedTotal = expectedTotal;
    displayedCurrency = expectedCurrency;
    preparedMethods.add(checkoutDraft?['payment_method_code']?.toString());
    final gate = prepareGate;
    if (gate != null) return gate.future;
    return preparedIntent;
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
    savedCardCalls++;
    displayedTotal = expectedTotal;
    displayedCurrency = expectedCurrency;
    this.savedCardId = savedCardId;
    return savedCardGate?.future ??
        const PaymentChargeResult(chargeId: 'pay_123', status: 'initiated');
  }

  @override
  Future<PaymentVerificationResult> verifyCharge(String chargeId) async {
    verifyCalls++;
    final gate = verificationGate;
    if (gate != null) return gate.future;
    return verification;
  }
}

void main() {
  test(
    'subscription charges carry the displayed plan price through either path',
    () async {
      for (final saved in [true, false]) {
        final payments = _Payments();
        final cubit = CardPaymentCubit(repository: payments)
          ..start(
            subscriptionId: 'subscription',
            savedCardId: saved ? 'saved' : null,
            expectedTotal: 10.45,
            expectedCurrency: 'SAR',
          );
        addTearDown(cubit.close);
        await (saved ? cubit.chargeSavedCard() : cubit.prepareMoyasarPayment());
        expect(payments.displayedTotal, 10.45);
        expect(payments.displayedCurrency, 'SAR');
      }
    },
  );
  test(
    'captured checkout retry verifies once without reopening a charge form',
    () async {
      final payments = _Payments()
        ..preparedIntent = MoyasarPaymentIntent.fromJson({
          'paymentId': 'pay_123',
          'amount': 1045,
          'currency': 'SAR',
          'verificationOnly': true,
          'reused': true,
        })
        ..verification = const PaymentVerificationResult(
          chargeId: 'pay_123',
          status: 'paid',
          verified: true,
          orderPaymentStatus: 'paid',
          finalizedOrder: {
            'order_id': 'o1',
            'order_number': '1',
            'grand_total': 10.45,
            'payment_status': 'paid',
          },
        );
      final cubit = CardPaymentCubit(repository: payments)
        ..start(
          checkoutDraft: {'idempotency_key': 'key', 'expected_total': 10.45},
        );
      addTearDown(cubit.close);
      final states = <CardPaymentStatus>[];
      final subscription = cubit.stream.listen(
        (state) => states.add(state.status),
      );
      addTearDown(subscription.cancel);
      await cubit.prepareMoyasarPayment();
      expect(cubit.state.status, CardPaymentStatus.paymentSucceeded);
      expect(await cubit.verifyCharge(), PaymentOutcome.succeeded);
      expect(states, isNot(contains(CardPaymentStatus.chargeCreated)));
      expect(payments.verifyCalls, 1);
    },
  );

  test(
    'provider capture without a matching persisted order remains recoverable',
    () async {
      for (final order in [
        null,
        {'order_id': 'o1', 'order_number': '1', 'grand_total': 12},
        {
          'order_id': 'o1',
          'order_number': '1',
          'grand_total': 10.45,
          'payment_status': 'unpaid',
        },
      ]) {
        final payments = _Payments()
          ..verification = PaymentVerificationResult(
            chargeId: 'pay_123',
            status: 'paid',
            verified: true,
            orderPaymentStatus: 'paid',
            finalizedOrder: order,
          );
        final cubit = CardPaymentCubit(repository: payments)
          ..start(
            checkoutDraft: {'idempotency_key': 'key', 'expected_total': 10.45},
          );
        addTearDown(cubit.close);
        await cubit.prepareMoyasarPayment();
        expect(await cubit.verifyCharge(), PaymentOutcome.pending);
        expect(cubit.state.finalizedOrder, isNull);
      }
    },
  );

  test('preparing a checkout does not report payment success', () async {
    final payments = _Payments();
    final cubit = CardPaymentCubit(repository: payments)
      ..start(checkoutDraft: {'idempotency_key': 'checkout-1'});
    addTearDown(cubit.close);

    await cubit.prepareMoyasarPayment();

    expect(payments.prepareCalls, 1);
    expect(payments.verifyCalls, 0);
    expect(cubit.state.status, CardPaymentStatus.chargeCreated);
    expect(cubit.state.chargeId, 'pay_123');
    expect(cubit.state.paymentAmountMinor, 1045);
  });

  test(
    'a stalled payment preparation fails instead of spinning forever',
    () async {
      final payments = _Payments()
        ..prepareGate = Completer<MoyasarPaymentIntent>();
      final cubit = CardPaymentCubit(
        repository: payments,
        requestTimeout: const Duration(milliseconds: 5),
      )..start(checkoutDraft: {'idempotency_key': 'checkout-1'});
      addTearDown(cubit.close);

      await cubit.prepareMoyasarPayment();

      expect(cubit.state.status, CardPaymentStatus.paymentFailed);
      expect(payments.prepareCalls, 1);
      payments.prepareGate!.complete(payments.preparedIntent);
    },
  );

  test('a prepared payment from the previous customer is discarded on account switch', () async {
    final payments = _Payments()
      ..prepareGate = Completer<MoyasarPaymentIntent>();
    final cubit = CardPaymentCubit(
      repository: payments,
      customerIdProvider: () => 'customer-a',
    )..start(checkoutDraft: {'idempotency_key': 'checkout-a'});
    addTearDown(cubit.close);

    final preparation = cubit.prepareMoyasarPayment();
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.status, CardPaymentStatus.creatingCharge);

    expect(cubit.applyCustomerIdentityTransition('customer-b'), isTrue);
    payments.prepareGate!.complete(payments.preparedIntent);
    await preparation;

    expect(cubit.state.status, CardPaymentStatus.initial);
    expect(cubit.state.chargeId, isNull);
  });

  test(
    'a reused pending intent reopens the provider form with the same ID',
    () async {
      final payments = _Payments()
        ..preparedIntent = const MoyasarPaymentIntent(
          paymentId: 'same-provider-id',
          amount: 1500,
          currency: 'SAR',
          description: 'Checkout',
          reused: true,
        );
      final cubit = CardPaymentCubit(repository: payments)
        ..start(
          checkoutDraft: {
            'idempotency_key': 'checkout-1',
            'payment_method_code': 'mada',
          },
        );
      addTearDown(cubit.close);

      await cubit.prepareMoyasarPayment();

      expect(cubit.state.status, CardPaymentStatus.chargeCreated);
      expect(cubit.state.chargeId, 'same-provider-id');
      expect(payments.verifyCalls, 0);
      expect(payments.preparedMethods, ['mada']);
    },
  );

  test('Card, Mada, and STC Pay all retain the server id on retry', () async {
    for (final method in const ['card', 'mada', 'stc_pay']) {
      final payments = _Payments()
        ..preparedIntent = const MoyasarPaymentIntent(
          paymentId: 'reused-provider-id',
          amount: 1500,
          currency: 'SAR',
          description: 'Checkout',
          reused: true,
        );
      final cubit = CardPaymentCubit(repository: payments)
        ..start(
          checkoutDraft: {
            'idempotency_key': 'checkout-$method',
            'payment_method_code': method,
          },
        );
      await cubit.prepareMoyasarPayment();

      expect(cubit.state.status, CardPaymentStatus.chargeCreated);
      expect(cubit.state.chargeId, 'reused-provider-id');
      expect(payments.verifyCalls, 0);
      expect(payments.preparedMethods, [method]);
      await cubit.close();
    }
  });

  test('only a server verified paid charge reports success', () async {
    final payments = _Payments();
    final cubit = CardPaymentCubit(repository: payments)..start(orderId: 'o1');
    addTearDown(cubit.close);
    await cubit.prepareMoyasarPayment();

    expect(await cubit.verifyCharge(), PaymentOutcome.succeeded);
    expect(cubit.state.status, CardPaymentStatus.paymentSucceeded);
  });

  test('unverified provider response cannot mark the order paid', () async {
    final payments = _Payments()
      ..verification = const PaymentVerificationResult(
        chargeId: 'pay_123',
        status: 'paid',
        verified: false,
        orderPaymentStatus: 'failed',
      );
    final cubit = CardPaymentCubit(repository: payments)..start(orderId: 'o1');
    addTearDown(cubit.close);
    await cubit.prepareMoyasarPayment();

    expect(await cubit.verifyCharge(), PaymentOutcome.failed);
    expect(cubit.state.status, CardPaymentStatus.paymentFailed);
  });

  test('pending 3DS verification stays pending', () async {
    final payments = _Payments()
      ..verification = const PaymentVerificationResult(
        chargeId: 'pay_123',
        status: 'initiated',
        verified: false,
        orderPaymentStatus: 'pending',
      );
    final cubit = CardPaymentCubit(repository: payments)..start(orderId: 'o1');
    addTearDown(cubit.close);
    await cubit.prepareMoyasarPayment();

    expect(await cubit.verifyCharge(), PaymentOutcome.pending);
    expect(cubit.state.status, CardPaymentStatus.paymentPending);
  });

  test(
    'a timed-out payment verification stays recoverable as pending',
    () async {
      final payments = _Payments()
        ..verificationGate = Completer<PaymentVerificationResult>();
      final cubit = CardPaymentCubit(
        repository: payments,
        requestTimeout: const Duration(milliseconds: 5),
      )..start(orderId: 'o1');
      addTearDown(cubit.close);
      await cubit.prepareMoyasarPayment();

      expect(await cubit.verifyCharge(), PaymentOutcome.pending);
      expect(cubit.state.status, CardPaymentStatus.paymentPending);
      payments.verificationGate!.complete(payments.verification);
    },
  );

  test('a response for another payment is rejected', () async {
    final payments = _Payments()
      ..verification = const PaymentVerificationResult(
        chargeId: 'someone-elses-payment',
        status: 'paid',
        verified: true,
        orderPaymentStatus: 'paid',
      );
    final cubit = CardPaymentCubit(repository: payments)..start(orderId: 'o1');
    addTearDown(cubit.close);
    await cubit.prepareMoyasarPayment();

    expect(await cubit.verifyCharge(), PaymentOutcome.pending);
    expect(cubit.state.status, CardPaymentStatus.paymentPending);
  });

  test('double tap charges a saved card once', () async {
    final payments = _Payments()
      ..savedCardGate = Completer<PaymentChargeResult>();
    final cubit = CardPaymentCubit(repository: payments)
      ..start(orderId: 'o1', savedCardId: 'card-1');
    addTearDown(cubit.close);

    final first = cubit.chargeSavedCard();
    await cubit.chargeSavedCard();
    expect(payments.savedCardCalls, 1);
    expect(payments.savedCardId, 'card-1');

    payments.savedCardGate!.complete(
      const PaymentChargeResult(chargeId: 'pay_123', status: 'initiated'),
    );
    await first;
    expect(cubit.state.status, CardPaymentStatus.chargeCreated);
  });

  test('known card rejection is explained only after server failure', () async {
    final payments = _Payments()
      ..verification = const PaymentVerificationResult(
        chargeId: 'pay_123',
        status: 'failed',
        verified: false,
        orderPaymentStatus: 'failed',
      );
    final cubit = CardPaymentCubit(repository: payments)
      ..start(subscriptionId: 'subscription-1');
    addTearDown(cubit.close);
    await cubit.prepareMoyasarPayment();
    expect(
      await cubit.verifyCharge(
        providerFailureMessage: 'DECLINED: INVALID CARD OR NOT FOUND',
      ),
      PaymentOutcome.failed,
    );
    expect(
      cubit.state.errorMessage,
      MoyasarCheckoutConfig.mode == 'sandbox'
          ? AppCopy.paymentSandboxCardNotRecognized
          : AppCopy.paymentCardNotRecognized,
    );
    expect(payments.savedCardCalls, 0);
  });

  test('untrusted decline text is never displayed', () async {
    final payments = _Payments()
      ..verification = const PaymentVerificationResult(
        chargeId: 'pay_123',
        status: 'failed',
        verified: false,
        orderPaymentStatus: 'failed',
      );
    final cubit = CardPaymentCubit(repository: payments)..start(orderId: 'o1');
    addTearDown(cubit.close);
    await cubit.prepareMoyasarPayment();
    await cubit.verifyCharge(
      providerFailureMessage:
          'DECLINED: INVALID CARD OR NOT FOUND private provider payload',
    );
    expect(cubit.state.errorMessage, AppCopy.paymentNotCompleted);
  });

  test(
    'redirect decline hint cannot override confirmed or pending status',
    () async {
      for (final pending in [false, true]) {
        final payments = _Payments()
          ..verification = PaymentVerificationResult(
            chargeId: 'pay_123',
            status: pending ? 'initiated' : 'paid',
            verified: !pending,
            orderPaymentStatus: pending ? 'pending' : 'paid',
          );
        final cubit = CardPaymentCubit(repository: payments)
          ..start(orderId: 'o1');
        addTearDown(cubit.close);
        await cubit.prepareMoyasarPayment();
        expect(
          await cubit.verifyCharge(
            providerFailureMessage: 'DECLINED: INVALID CARD OR NOT FOUND',
          ),
          pending ? PaymentOutcome.pending : PaymentOutcome.succeeded,
        );
        expect(cubit.state.errorMessage, isNull);
      }
    },
  );

  test('a stalled saved-card charge releases the busy state', () async {
    final payments = _Payments()
      ..savedCardGate = Completer<PaymentChargeResult>();
    final cubit =
        CardPaymentCubit(
          repository: payments,
          requestTimeout: const Duration(milliseconds: 5),
        )..start(
          savedCardId: 'card-1',
          checkoutDraft: {'idempotency_key': 'checkout-1'},
        );
    addTearDown(cubit.close);

    await cubit.chargeSavedCard();

    expect(cubit.state.status, CardPaymentStatus.paymentFailed);
    expect(payments.savedCardCalls, 1);
    payments.savedCardGate!.complete(
      const PaymentChargeResult(chargeId: 'pay_123', status: 'initiated'),
    );
  });
}
