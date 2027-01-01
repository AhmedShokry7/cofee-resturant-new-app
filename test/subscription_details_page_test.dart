import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toastification/toastification.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/branch/data/model/branch_model.dart';
import 'package:new_coffee/features/branch/data/repositories/branch_repository.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';
import 'package:new_coffee/features/payment/presentation/manager/saved_cards/saved_cards_cubit.dart';
import 'package:new_coffee/features/payment/presentation/views/card_payment_page.dart';

import 'support/empty_saved_cards_repository.dart';
import 'support/payment_method_repository_fake.dart';
import 'support/toastification_test_setup.dart';

import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan_product.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_usage.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_preorder_repository.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_pickup_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_pickup_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_details_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plans_page.dart';
import 'package:new_coffee/shared/utils/formatters.dart';

/// My subscription is the page a customer reads before spending a cup, so a
/// side failure that throws the whole page away is the defect this file is
/// written for: the facts stay on screen and each action answers on its own.
class _FakeRepository implements SubscriptionRepository {
  _FakeRepository({this.plansToReturn = const [], this.subscriptionToReturn});

  List<SubscriptionPlan> plansToReturn;
  CustomerSubscription? subscriptionToReturn;
  List<CustomerSubscription>? subscriptionsToReturn;

  Object? plansError;
  Object? renewError;
  Object? cancelError;
  Object? setAutoRenewError;
  Object? qrError;

  String qrTokenToReturn = 'qr-1';
  int plansCalls = 0;
  int renewCalls = 0;
  int cancelCalls = 0;
  int autoRenewCalls = 0;
  int qrCalls = 0;

  /// The subscription the renewal created, so the page can be proved to pay
  /// that row and not the one it was already showing.
  CustomerSubscription renewedToReturn = const CustomerSubscription(
    id: 'renewed-1',
    planId: 'plan-1',
  );

  /// Holds a write open so the buttons can be looked at while it is in flight.
  Completer<CustomerSubscription>? renewGate;

  List<SubscriptionUsage> usageToReturn = const [];
  Object? usageError;

  @override
  Future<List<SubscriptionPlan>> plans({String? branchId}) async {
    plansCalls++;
    final error = plansError;
    if (error != null) throw error;
    return plansToReturn;
  }

  @override
  Future<CustomerSubscription?> mySubscription() async => subscriptionToReturn;

  @override
  Future<List<CustomerSubscription>> mySubscriptions() async =>
      subscriptionsToReturn ??
      (subscriptionToReturn == null ? const [] : [subscriptionToReturn!]);

  @override
  Future<List<SubscriptionUsage>> usageHistory({String? subscriptionId}) async {
    final error = usageError;
    if (error != null) throw error;
    return usageToReturn;
  }

  @override
  Future<List<SubscriptionPlanProduct>> planProducts(String planId) async =>
      const [];

  @override
  Future<CustomerSubscription> renew({
    required String subscriptionId,
    required String branchId,
    required String paymentReference,
    required String idempotencyKey,
  }) async {
    renewCalls++;
    final gate = renewGate;
    if (gate != null) return gate.future;
    final error = renewError;
    if (error != null) throw error;
    return subscriptionToReturn = renewedToReturn;
  }

  @override
  Future<Map<String, dynamic>> paymentQuote({
    required String subscriptionId,
  }) async => {
    'ready': true,
    'environment': 'production',
    'amount': 149,
    'currency_code': 'SAR',
  };

  @override
  Future<void> cancel({required String subscriptionId}) async {
    cancelCalls++;
    final error = cancelError;
    if (error != null) throw error;
    final current = subscriptionToReturn;
    if (current != null) {
      subscriptionToReturn = current.copyWith(status: 'cancelled');
    }
  }

  @override
  Future<void> setAutoRenew({
    required String subscriptionId,
    required bool enabled,
  }) async {
    autoRenewCalls++;
    final error = setAutoRenewError;
    if (error != null) throw error;
  }

  @override
  Future<String> generateQrToken({required String subscriptionId}) async {
    qrCalls++;
    final error = qrError;
    if (error != null) throw error;
    return qrTokenToReturn;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeFiscalRepository extends _FakeRepository
    implements SubscriptionFiscalInvoiceDelivery {
  _FakeFiscalRepository({super.plansToReturn, super.subscriptionToReturn});

  final documentRequests = <Map<String, Object?>>[];

  @override
  Future<List<Map<String, dynamic>>> fiscalInvoices(
    String subscriptionId,
  ) async => [
    {
      'invoice_id': 'invoice-sub-1',
      'invoice_number': 'SUB-INV-1',
      'document_status': 'available',
      'delivery_history': const [],
      'adjustments': const [],
    },
  ];

  @override
  Future<Map<String, dynamic>?> fiscalDocument(
    String documentId, {
    required bool adjustment,
    required String intent,
    required String artifact,
  }) async {
    documentRequests.add({
      'document_id': documentId,
      'adjustment': adjustment,
      'intent': intent,
      'artifact': artifact,
    });
    return null;
  }
}

class _FakeBranchRepository implements BranchRepository {
  @override
  Future<List<Branch>> activeBranches() async => const [
    Branch(id: 'branch-1', code: 'test', nameAr: 'اختبار', nameEn: 'Test'),
  ];
}

class _FakePayment implements PaymentRepository {
  Future<PaymentChargeResult> createCharge({
    required String orderId,
    required String idempotencyKey,
    bool saveCard = false,
    String? savedCardId,
    String? sourceToken,
  }) async => const PaymentChargeResult(
    chargeId: 'ch_1',
    status: 'INITIATED',
    transactionUrl: 'https://example.test/3ds',
  );

  Future<PaymentChargeResult> createSubscriptionCharge({
    required String subscriptionId,
    required String idempotencyKey,
    bool saveCard = false,
    String? savedCardId,
    String? sourceToken,
  }) async => const PaymentChargeResult(
    chargeId: 'ch_1',
    status: 'INITIATED',
    transactionUrl: 'https://example.test/3ds',
  );

  @override
  Future<PaymentVerificationResult> verifyCharge(String chargeId) async =>
      PaymentVerificationResult(
        chargeId: chargeId,
        status: 'CAPTURED',
        verified: true,
        orderPaymentStatus: 'paid',
      );
}

final _start = DateTime(2026, 10, 1);
final _end = DateTime(2027, 12, 1);

const _plan = SubscriptionPlan(
  id: 'plan-1',
  code: 'monthly',
  nameAr: 'باقة شهرية',
  nameEn: 'Monthly plan',
  price: 149,
  cupsPerCycle: 30,
);

CustomerSubscription _subscription({
  String status = 'active',
  int cupsEntitled = 10,
  int cupsUsed = 3,
}) => CustomerSubscription(
  id: 'sub-old',
  planId: 'plan-1',
  planNameAr: 'باقة شهرية',
  planNameEn: 'Monthly plan',
  status: status,
  startsAt: _start,
  endsAt: _end,
  cupsEntitled: cupsEntitled,
  cupsUsed: cupsUsed,
);

void _setSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 1400) * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpPage(
  WidgetTester tester,
  _FakeRepository repo, {
  bool openSubscription = true,
  SubscriptionPickupRepository? pickupRepository,
}) async {
  final branch = BranchCubit(repository: _FakeBranchRepository());
  addTearDown(branch.close);
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider<SubscriptionRepository>.value(value: repo),
          RepositoryProvider<PaymentRepository>.value(value: _FakePayment()),
          RepositoryProvider<PaymentMethodRepository>.value(
            value: const TestPaymentMethodRepository(),
          ),
        ],
        child: BlocProvider(
          create: (_) =>
              SavedCardsCubit(repository: EmptySavedCardsRepository()),
          child: MaterialApp(
            routes: {
              SubscriptionPlansPage.routeName: (context) =>
                  const Scaffold(body: Text('plans page')),
            },
            home: BlocProvider.value(
              value: branch,
              child: SubscriptionDetailsPage(
                pickupRepository: pickupRepository,
                initialSubscriptionId: openSubscription
                    ? repo.subscriptionToReturn?.id
                    : null,
                preorderRepository: SubscriptionPreorderRepository(
                  rpc: (name, params) async => const <dynamic>[],
                ),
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
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocale.instance.debugSet(AppLanguage.english);
    resetToastificationForTest();
  });

  tearDown(() => SupabaseService.debugReset());
  tearDown(resetToastificationForTest);

  testWidgets('a guest is asked to sign in and no read is made', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(false);
    final repository = _FakeRepository();

    await _pumpPage(tester, repository);
    await tester.pumpAndSettle();

    expect(find.text(S.signInRequired), findsOneWidget);
    expect(repository.plansCalls, 0);
  });

  testWidgets('a customer without a subscription is sent to the plans', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    await _pumpPage(tester, _FakeRepository());
    await tester.pumpAndSettle();

    expect(find.text(S.noSubscriptionYet), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, S.browsePlans));
    await tester.pumpAndSettle();
    expect(find.text('plans page'), findsOneWidget);
  });

  testWidgets('a page that has never been read says so and offers a retry', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository = _FakeRepository()..plansError = StateError('offline');

    await _pumpPage(tester, repository);
    await tester.pumpAndSettle();

    expect(find.text(S.couldNotLoadSubscription), findsOneWidget);
    expect(
      find.textContaining('offline'),
      findsNothing,
      reason: 'the backend message is never shown to the customer',
    );

    repository.plansError = null;
    await tester.tap(find.widgetWithText(FilledButton, S.retry));
    await tester.pumpAndSettle();

    expect(repository.plansCalls, 2);
    expect(find.text(S.noSubscriptionYet), findsOneWidget);
  });

  testWidgets('the subscription is read as facts, in the customer language', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository =
        _FakeRepository(
            plansToReturn: const [_plan],
            subscriptionToReturn: _subscription(),
          )
          ..usageToReturn = [
            SubscriptionUsage(
              id: 'u1',
              subscriptionId: 'sub-old',
              branchId: 'b1',
              quantity: 2,
              createdAt: null,
            ),
            SubscriptionUsage(
              id: 'u2',
              subscriptionId: 'sub-old',
              branchId: 'b1',
              method: 'cashier',
              createdAt: _start,
            ),
          ];

    await _pumpPage(tester, repository);
    await tester.pumpAndSettle();

    expect(find.text('Monthly plan'), findsOneWidget);
    // The status is the chip beside the plan name in the summary card.
    expect(find.text(S.subscriptionActive), findsOneWidget);
    // Both dates are printed once as a labelled fact of the subscription, and
    // the history row that spent a cup on the same day prints its bare date.
    expect(
      find.text('${S.subscriptionStart}: ${Formatters.date(_start)}'),
      findsOneWidget,
    );
    expect(
      find.text('${S.subscriptionEnd}: ${Formatters.date(_end)}'),
      findsOneWidget,
    );
    expect(find.text(Formatters.date(_start)), findsOneWidget);
    // The balance headline shows remaining over total entitlement.
    expect(find.text('7 / 10'), findsOneWidget);

    // A history row is a cup count and a method, never a bare number and never
    // the column word.
    expect(find.text(S.cupsCount(2)), findsOneWidget);
    expect(find.text(S.usageByCashier), findsOneWidget);
    expect(find.text(S.usageByQr), findsOneWidget);
  });

  testWidgets(
    'active plan opens fulfilment for same subscription without payment',
    (tester) async {
      _setSurface(tester);
      SupabaseService.debugSetSignedIn(true);
      final repository = _FakeRepository(
        plansToReturn: [_plan],
        subscriptionToReturn: _subscription(),
      );
      final names = <String>[];
      await _pumpPage(
        tester,
        repository,
        pickupRepository: SubscriptionPickupRepository(
          customerIdProvider: () => 'fixture-owner',
          rpc: (name, params) async {
            names.add(name);
            expect(params['p_subscription_id'], 'sub-old');
            return <dynamic>[];
          },
        ),
      );
      final open = find.text(S.pickupRequestTitle);
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.byType(SubscriptionPickupPage), findsOneWidget);
      expect(find.byType(CardPaymentPage), findsNothing);
      expect(repository.renewCalls, 0);
      expect(
        names,
        containsAll([
          'subscription_pickup_branches',
          'my_subscription_pickup_requests',
        ]),
      );
    },
  );

  testWidgets('show QR opens a scannable pass image', (tester) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository = _FakeRepository(
      plansToReturn: const [_plan],
      subscriptionToReturn: _subscription(),
    );

    await _pumpPage(
      tester,
      repository,
      pickupRepository: SubscriptionPickupRepository(
        rpc: (name, params) async => [
          {
            'id': 'pickup-1',
            'request_number': 'SUB-1',
            'subscription_id': repository.subscriptionToReturn!.id,
            'branch_id': 'branch-1',
            'branch_name_ar': 'فرع',
            'branch_name_en': 'Branch',
            'pickup_date': '2026-12-26',
            'status': 'ready',
            'quantity': 1,
            'pickup_code': '00000001',
            'remaining_cups': 4,
            'cups_reserved': 1,
            'created_at': '2026-12-26T12:00:00Z',
            'lines': <dynamic>[],
          },
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(S.showQrCode));
    await tester.pumpAndSettle();

    expect(
      repository.qrCalls,
      0,
      reason:
          'display the confirmed pickup code without issuing a new redemption',
    );
    expect(find.text(S.pickupRequestCode), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.size == const Size.square(224),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(S.ok));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'failed pickup history disables QR but keeps subscription facts',
    (tester) async {
      _setSurface(tester);
      SupabaseService.debugSetSignedIn(true);
      final repository = _FakeRepository(
        plansToReturn: const [_plan],
        subscriptionToReturn: _subscription(),
      )..qrError = StateError('offline');

      await _pumpPage(
        tester,
        repository,
        pickupRepository: SubscriptionPickupRepository(
          rpc: (name, params) async => throw StateError('offline'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, S.showQrCode),
            )
            .onPressed,
        isNull,
      );
      expect(repository.qrCalls, 0);
      expect(
        find.text('Monthly plan'),
        findsOneWidget,
        reason: 'the pass is one button on a page full of facts',
      );
      expect(find.text(S.couldNotLoadSubscription), findsNothing);
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('an auto-renew the server refused is its own line', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository = _FakeRepository(
      plansToReturn: const [_plan],
      subscriptionToReturn: _subscription(),
    )..setAutoRenewError = StateError('offline');

    await _pumpPage(tester, repository);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(find.text(S.couldNotSaveAutoRenew), findsOneWidget);
    expect(find.text('Monthly plan'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      false,
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a pending payment cannot start another renewal', (tester) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository = _FakeRepository(
      plansToReturn: const [_plan],
      subscriptionToReturn: _subscription(status: 'pending_payment'),
    );

    await _pumpPage(tester, repository);
    await tester.pumpAndSettle();

    expect(find.text(S.checkPaymentStatus), findsOneWidget);
    expect(find.text(S.renew), findsNothing);
    expect(repository.renewCalls, 0);
  });
  testWidgets('a refresh that failed leaves the facts with a notice', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository = _FakeRepository(
      plansToReturn: const [_plan],
      subscriptionToReturn: _subscription(status: 'pending_payment'),
    );

    await _pumpPage(tester, repository);
    await tester.pumpAndSettle();
    expect(find.text('Monthly plan'), findsOneWidget);

    repository.plansError = StateError('offline');
    await tester.tap(find.widgetWithText(OutlinedButton, S.checkPaymentStatus));
    await tester.pumpAndSettle();

    expect(find.text('Monthly plan'), findsOneWidget);
    expect(find.text(S.subscriptionOutdated), findsOneWidget);
    expect(find.text(S.couldNotLoadSubscription), findsNothing);

    repository.plansError = null;
    await tester.tap(find.widgetWithText(TextButton, S.retry).first);
    await tester.pumpAndSettle();
    expect(find.text(S.subscriptionOutdated), findsNothing);
  });

  testWidgets('pending payment resumes the existing subscription once', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository = _FakeRepository(
      plansToReturn: const [_plan],
      subscriptionToReturn: _subscription(status: 'pending_payment'),
    );
    await _pumpPage(tester, repository);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, S.continueToPayment),
    );
    button.onPressed!();
    button.onPressed!();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Credit or debit card'));
    await tester.pump();
    await tester.tap(find.text(S.continueToPayment));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final page = tester.widget<CardPaymentPage>(find.byType(CardPaymentPage));
    expect(page.subscriptionId, 'sub-old');
    expect(page.amount, 149);
    expect(repository.renewCalls, 0);
    expect(repository.plansCalls, 1);
    expect(find.byType(CardPaymentPage, skipOffstage: false), findsOneWidget);
    Navigator.of(tester.element(find.byType(CardPaymentPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(CardPaymentPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unpriced pending subscription opens no payment', (tester) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository = _FakeRepository(
      subscriptionToReturn: _subscription(status: 'pending_payment'),
    );
    await _pumpPage(tester, repository);
    await tester.tap(find.widgetWithText(FilledButton, S.continueToPayment));
    await tester.pumpAndSettle();
    expect(find.byType(CardPaymentPage), findsNothing);
    expect(find.text(S.paymentPreparationUnavailable), findsOneWidget);
    expect(repository.renewCalls, 0);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('renewal opens the payment for the row the renewal created', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository = _FakeRepository(
      plansToReturn: const [_plan],
      subscriptionToReturn: _subscription(),
    );

    await _pumpPage(tester, repository);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, S.renew));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Credit or debit card'));
    await tester.pump();
    await tester.tap(find.text(S.continueToPayment));
    // The card form animates while it waits for the hosted session.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(repository.renewCalls, 1);
    final page = tester.widget<CardPaymentPage>(find.byType(CardPaymentPage));
    expect(
      page.subscriptionId,
      'renewed-1',
      reason: 'the old row is a cycle that is already spent',
    );
    expect(page.amount, 149);

    Navigator.of(tester.element(find.byType(CardPaymentPage))).pop();
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a renewal whose plan is not priced opens no payment', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final repository =
        _FakeRepository(
            plansToReturn: const [_plan],
            subscriptionToReturn: _subscription(),
          )
          ..renewedToReturn = const CustomerSubscription(
            id: 'renewed-9',
            planId: 'plan-gone',
          );

    await _pumpPage(tester, repository);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, S.renew));
    await tester.pumpAndSettle();

    expect(find.text(S.couldNotPriceRenewal), findsOneWidget);
    expect(
      find.byType(CardPaymentPage),
      findsNothing,
      reason: 'an unknown plan price is never charged as a free renewal',
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a renewal in flight disables every write', (tester) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final gate = Completer<CustomerSubscription>();
    final repository = _FakeRepository(
      plansToReturn: const [_plan],
      subscriptionToReturn: _subscription(),
    )..renewGate = gate;

    await _pumpPage(tester, repository);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, S.renew));
    await tester.pump();

    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, S.renew))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, S.cancel))
          .onPressed,
      isNull,
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );
    expect(repository.renewCalls, 1);
  });

  testWidgets(
    'a cancelled subscription remains visible without an active pass',
    (tester) async {
      _setSurface(tester);
      SupabaseService.debugSetSignedIn(true);
      final repository = _FakeRepository(
        plansToReturn: const [_plan],
        subscriptionToReturn: _subscription(),
      );

      await _pumpPage(tester, repository);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, S.cancel));
      await tester.pumpAndSettle();

      expect(repository.cancelCalls, 1);
      expect(find.text('Monthly plan'), findsOneWidget);
      expect(find.text(S.subscriptionCancelled), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, S.cancel), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, S.cancel),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets('cancelled subscriptions are hidden from the overview', (
    tester,
  ) async {
    _setSurface(tester);
    SupabaseService.debugSetSignedIn(true);
    final first = _subscription(status: 'cancelled');
    final second = CustomerSubscription(
      id: 'sub-old-2',
      planId: first.planId,
      planNameAr: first.planNameAr,
      planNameEn: first.planNameEn,
      status: 'cancelled',
      startsAt: first.startsAt,
      endsAt: first.endsAt,
      cupsEntitled: first.cupsEntitled,
      cupsUsed: first.cupsUsed,
    );
    final repository = _FakeRepository(
      plansToReturn: const [_plan],
      subscriptionToReturn: first,
    )..subscriptionsToReturn = [first, second];

    await _pumpPage(tester, repository, openSubscription: false);

    expect(find.text(S.noSubscriptionYet), findsOneWidget);
    expect(find.text(S.previousSubscriptions(2)), findsNothing);
    expect(find.text('Monthly plan'), findsNothing);
  });

  testWidgets(
    'subscription fiscal archive exposes authorized view and XML actions',
    (tester) async {
      _setSurface(tester);
      SupabaseService.debugSetSignedIn(true);
      final repository = _FakeFiscalRepository(
        plansToReturn: const [_plan],
        subscriptionToReturn: _subscription(),
      );

      await _pumpPage(tester, repository);

      expect(find.text(S.subscriptionFiscalInvoices), findsOneWidget);
    expect(find.textContaining('SUB-INV-1'), findsOneWidget);
      expect(find.text(S.viewInvoiceDocument), findsOneWidget);
      expect(find.text(S.invoiceDownloadXml), findsOneWidget);

      await tester.ensureVisible(find.text(S.viewInvoiceDocument));
      await tester.tap(find.text(S.viewInvoiceDocument));
      await tester.pumpAndSettle();

      expect(repository.documentRequests, [
        {
          'document_id': 'invoice-sub-1',
          'adjustment': false,
          'intent': 'view',
          'artifact': 'pdfa3_xml',
        },
      ]);
    },
  );
}
