import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/features/payment/data/model/saved_card_model.dart';
import 'package:new_coffee/features/payment/data/repositories/saved_cards_repository.dart';
import 'package:new_coffee/features/payment/presentation/manager/saved_cards/saved_cards_cubit.dart';
import 'package:new_coffee/features/payment/presentation/views/card_payment_page.dart';
import 'package:new_coffee/features/payment/presentation/views/subscription_payment_method_page.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan_product.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plan_details_page.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';

import 'support/empty_saved_cards_repository.dart';
import 'support/payment_method_repository_fake.dart';
import 'support/toastification_test_setup.dart';

/// The plan page is where a customer decides to pay, so every line it prints
/// has to be a sentence they can read and the one button it offers has to
/// charge exactly what is on screen.
class _FakeRepository implements SubscriptionRepository {
  _FakeRepository({this.productsToReturn = const []});

  List<SubscriptionPlanProduct> productsToReturn;

  /// Why the product list refuses, so the page is proved to keep the plan it
  /// already printed.
  Object? productsError;

  /// Why the write refuses, so the page is proved to open no payment for a
  /// subscription it did not create.
  Object? subscribeError;

  /// Holds a subscribe open so a second tap can be made while the first one is
  /// still in flight.
  Completer<CustomerSubscription>? subscribeGate;

  int subscribeCalls = 0;
  int productsCalls = 0;
  String? lastProductsPlanId;
  Map<String, dynamic>? savedBuyer;

  @override
  Future<List<SubscriptionPlanProduct>> planProducts(String planId) async {
    productsCalls++;
    lastProductsPlanId = planId;
    final error = productsError;
    if (error != null) throw error;
    return productsToReturn;
  }

  @override
  Future<CustomerSubscription> subscribe({
    required String planId,
    required String branchId,
    required bool autoRenew,
    required String idempotencyKey,
  }) async {
    subscribeCalls++;
    final gate = subscribeGate;
    if (gate != null) return gate.future;
    final error = subscribeError;
    if (error != null) throw error;
    return CustomerSubscription(
      id: 'sub-$subscribeCalls',
      planId: planId,
      autoRenew: autoRenew,
    );
  }

  @override
  Future<void> setInvoiceBuyer({
    required String subscriptionId,
    required Map<String, dynamic>? buyer,
  }) async {
    savedBuyer = buyer;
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
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// A plan whose columns hold the database's own words, so the page is proved to
/// translate them.
const SubscriptionPlan _plan = SubscriptionPlan(
  id: 'plan-1',
  code: 'monthly',
  nameAr: 'الباقة الشهرية',
  nameEn: 'Monthly plan',
  descriptionEn: 'Sixty cups a month',
  price: 149,
  currencyCode: 'SAR',
  durationDays: 30,
  cupsPerCycle: 60,
  rolloverCapCups: 10,
  renewalPolicy: 'auto',
  productScope: 'all',
);

const SubscriptionPlan _selectedProductsPlan = SubscriptionPlan(
  id: 'plan-2',
  code: 'latte',
  nameAr: 'باقة اللاتيه',
  nameEn: 'Latte plan',
  price: 99,
  productScope: 'selected',
  bonusType: 'credit',
  bonusValue: 25,
);

void _setSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 1400) * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpPage(
  WidgetTester tester,
  SubscriptionRepository repo,
  SubscriptionPlan plan, {
  SavedCardsRepository? savedCardsRepository,
}) async {
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider<SubscriptionRepository>.value(value: repo),
          RepositoryProvider<PaymentRepository>(create: (_) => _FakePayment()),
          RepositoryProvider<PaymentMethodRepository>(
            create: (_) => const TestPaymentMethodRepository(),
          ),
        ],
        child: BlocProvider(
          create: (_) => SavedCardsCubit(
            repository: savedCardsRepository ?? EmptySavedCardsRepository(),
          ),
          child: MaterialApp(
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: const [Locale('en'), Locale('ar')],
            home: SubscriptionPlanDetailsPage(plan: plan, branchId: 'branch-1'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppLocale.instance.debugSet(AppLanguage.english);
    resetToastificationForTest();
  });
  tearDown(resetToastificationForTest);

  testWidgets('the plan is printed as sentences, not as column values', (
    tester,
  ) async {
    _setSurface(tester);
    final repository = _FakeRepository();

    await _pumpPage(tester, repository, _plan);
    await tester.pumpAndSettle();

    // The name is printed twice: as the bar the customer is standing under and
    // as the heading that wraps when the name is too long for the bar.
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Monthly plan'),
      ),
      findsOneWidget,
    );
    expect(find.text('Monthly plan'), findsNWidgets(2));
    expect(find.text('Sixty cups a month'), findsOneWidget);
    expect(
      find.text('${S.priceLabel}: ${Formatters.price(149, 'SAR')}'),
      findsOneWidget,
    );
    expect(
      find.text('${S.durationLabel}: ${_plan.durationLabel}'),
      findsOneWidget,
    );
    expect(find.text('${S.cupsPerCycle}: ${S.cupsCount(60)}'), findsOneWidget);
    expect(
      find.text('${S.renewalLabel}: ${S.renewalAutomatic}'),
      findsOneWidget,
    );
    expect(find.text('${S.productsLabel}: ${S.allProducts}'), findsOneWidget);
    // The words the columns hold are never shown to the customer.
    expect(find.text('auto'), findsNothing);
    expect(find.text('all'), findsNothing);
    // A plan that hands out no credit does not offer a line about it.
    expect(find.text(S.extraCredit), findsNothing);
  });

  testWidgets('a plan covering every product reads no product list', (
    tester,
  ) async {
    _setSurface(tester);
    final repository = _FakeRepository();

    await _pumpPage(tester, repository, _plan);
    await tester.pumpAndSettle();

    expect(repository.productsCalls, 0);
    expect(find.text(S.includedProducts), findsNothing);
  });

  testWidgets('a plan of selected products names them, with their price', (
    tester,
  ) async {
    _setSurface(tester);
    final repository = _FakeRepository(
      productsToReturn: const [
        SubscriptionPlanProduct(
          id: 'p1',
          nameAr: 'لاتيه',
          nameEn: 'Latte',
          price: 18,
          imageUrl: 'assets/images/product.png',
        ),
      ],
    );

    await _pumpPage(tester, repository, _selectedProductsPlan);
    await tester.pumpAndSettle();

    expect(repository.lastProductsPlanId, 'plan-2');
    expect(find.text(S.includedProducts), findsOneWidget);
    expect(find.text('Latte'), findsOneWidget);
    expect(find.text(Formatters.price(18, 'SAR')), findsOneWidget);
    // The picture is the shared loader, not a second copy of it.
    expect(find.byType(DbImage), findsOneWidget);
    // This one does hand out credit, so it is stated.
    expect(
      find.text('${S.extraCredit}: ${Formatters.amount(25)}'),
      findsOneWidget,
    );
  });

  testWidgets('a product list that failed says so and keeps the plan', (
    tester,
  ) async {
    _setSurface(tester);
    final repository = _FakeRepository()..productsError = StateError('offline');

    await _pumpPage(tester, repository, _selectedProductsPlan);
    await tester.pumpAndSettle();

    expect(find.text(S.couldNotLoadPlanProducts), findsOneWidget);
    expect(find.text(S.retry), findsOneWidget);
    expect(
      find.textContaining('offline'),
      findsNothing,
      reason: 'the backend message is never shown to the customer',
    );
    // The plan the customer is paying for is still on screen.
    expect(find.text('Latte plan'), findsNWidgets(2));

    repository.productsError = null;
    await tester.tap(find.text(S.retry));
    await tester.pumpAndSettle();

    expect(repository.productsCalls, 2);
    expect(find.text(S.couldNotLoadPlanProducts), findsNothing);
    expect(find.text(S.noProductsYet), findsOneWidget);
  });

  testWidgets('the payment is opened for the subscription just created', (
    tester,
  ) async {
    _setSurface(tester);
    final repository = _FakeRepository();

    await _pumpPage(tester, repository, _plan);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, S.subscribeNow));
    await tester.pumpAndSettle();

    await tester.tap(find.text(S.subscriptionBuyerIndividual));
    await tester.pumpAndSettle();

    expect(find.text(S.morePaymentOptions), findsOneWidget);
    expect(find.text('Credit or debit card'), findsOneWidget);
    await tester.tap(find.text('Credit or debit card'));
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, S.continueToPayment),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text(S.continueToPayment));
    // The card form animates while it waits for the hosted session, so the
    // route is stepped by hand instead of settled.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // debugDumpApp();
    expect(find.byType(SubscriptionPaymentMethodPage), findsNothing);

    final page = tester.widget<CardPaymentPage>(find.byType(CardPaymentPage));
    expect(page.subscriptionId, 'sub-1');
    expect(page.amount, 149);
    expect(page.currency, 'SAR');

    Navigator.of(tester.element(find.byType(CardPaymentPage))).pop();
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a saved card is an explicit choice for a new subscription', (
    tester,
  ) async {
    _setSurface(tester);
    final repository = _FakeRepository();
    final savedCardRepository = _OneSavedCardRepository();

    await _pumpPage(
      tester,
      repository,
      _plan,
      savedCardsRepository: savedCardRepository,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, S.subscribeNow));
    await tester.pumpAndSettle();

    await tester.tap(find.text(S.subscriptionBuyerIndividual));
    await tester.pumpAndSettle();

    expect(find.textContaining('**** **** **** 4242'), findsOneWidget);
    expect(find.byType(CardPaymentPage), findsNothing);
    await tester.tap(find.textContaining('**** **** **** 4242'));
    await tester.pump();
    await tester.tap(find.text(S.continueToPayment));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    final page = tester.widget<CardPaymentPage>(find.byType(CardPaymentPage));
    expect(page.savedCardId, 'saved-visa');
    expect(page.paymentMethod, 'card');

    Navigator.of(tester.element(find.byType(CardPaymentPage))).pop();
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets(
    'company invoice details are validated and saved before payment',
    (tester) async {
      _setSurface(tester);
      final repository = _FakeRepository();

      await _pumpPage(tester, repository, _plan);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, S.subscribeNow));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Synthetic Company');
      await tester.enterText(fields.at(1), '310122393500013');
      await tester.enterText(fields.at(2), 'Test Street');
      await tester.enterText(fields.at(3), 'Test District');
      await tester.enterText(fields.at(4), 'Riyadh');
      await tester.enterText(fields.at(5), '1234');
      await tester.enterText(fields.at(6), '5678');
      await tester.enterText(fields.at(7), '12345');
      await tester.tap(find.text(S.subscriptionBuyerContinue));
      await tester.pumpAndSettle();

      expect(repository.savedBuyer, {
        'kind': 'business',
        'name': 'Synthetic Company',
        'vatNumber': '310122393500013',
        'address': {
          'street': 'Test Street',
          'district': 'Test District',
          'city': 'Riyadh',
          'buildingNumber': '1234',
          'additionalNumber': '5678',
          'postalCode': '12345',
          'country': 'SA',
        },
      });
      expect(repository.subscribeCalls, 1);
      expect(find.text(S.morePaymentOptions), findsOneWidget);
    },
  );

  testWidgets('invalid business VAT does not create a subscription', (
    tester,
  ) async {
    _setSurface(tester);
    final repository = _FakeRepository();

    await _pumpPage(tester, repository, _plan);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, S.subscribeNow));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'not-a-vat-number',
    );
    await tester.tap(find.text(S.subscriptionBuyerContinue));
    await tester.pumpAndSettle();

    expect(find.text(S.subscriptionBuyerVatInvalid), findsOneWidget);
    expect(repository.subscribeCalls, 0);
    expect(find.byType(SubscriptionPlanDetailsPage), findsOneWidget);
  });

  testWidgets('a refused subscribe opens no payment', (tester) async {
    _setSurface(tester);
    final repository = _FakeRepository()
      ..subscribeError = StateError('permission denied for subscribe');

    await _pumpPage(tester, repository, _plan);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, S.subscribeNow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.subscriptionBuyerIndividual));
    await tester.pumpAndSettle();

    expect(find.text(S.couldNotStartSubscription), findsOneWidget);
    expect(find.byType(CardPaymentPage), findsNothing);
    expect(
      find.textContaining('permission denied'),
      findsNothing,
      reason: 'the backend message is never shown to the customer',
    );
  });

  testWidgets('the second tap while the first is unpaid writes nothing', (
    tester,
  ) async {
    _setSurface(tester);
    final repository = _FakeRepository()..subscribeGate = Completer();

    await _pumpPage(tester, repository, _plan);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, S.subscribeNow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.subscriptionBuyerIndividual));
    await tester.pump();

    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, S.subscribeNow),
    );
    expect(
      button.onPressed,
      isNull,
      reason: 'the button cannot say what a second tap would do',
    );

    await tester.tap(find.widgetWithText(FilledButton, S.subscribeNow));
    await tester.pump();

    expect(repository.subscribeCalls, 1);
  });
}

/// The hosted checkout is only reached through [CardPaymentPage], which needs a
/// payment repository to exist; no charge is made by these tests.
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

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _OneSavedCardRepository implements SavedCardsRepository {
  static const _card = SavedCardModel(
    id: 'saved-visa',
    brand: CardBrand.visa,
    last4: '4242',
    holder: 'Test Customer',
    expiry: '12/30',
  );

  @override
  Future<List<SavedCardModel>> listSavedCards() async => const [_card];

  @override
  Future<SavedCardModel> saveCard({
    required String number,
    required String expiryMonth,
    required String expiryYear,
    required String cvv,
    required String holderName,
  }) => throw UnimplementedError();

  @override
  Future<void> deleteSavedCard(String id) => throw UnimplementedError();

  @override
  Future<void> setDefaultCard(String id) => throw UnimplementedError();
}
