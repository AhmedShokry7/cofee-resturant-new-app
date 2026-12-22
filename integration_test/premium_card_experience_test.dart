import 'dart:async';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart'
    as cupertino_localizations
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart' show GlobalKey, RepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' as material_ui;
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/payment/data/model/saved_card_model.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_payment_repository.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/payment/data/repositories/saved_cards_repository.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_cubit.dart';
import 'package:new_coffee/features/payment/presentation/manager/saved_cards/saved_cards_cubit.dart';
import 'package:new_coffee/features/payment/presentation/views/add_card_page.dart';
import 'package:new_coffee/features/payment/presentation/views/card_payment_page.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/card_preview.dart';

late IntegrationTestWidgetsFlutterBinding _binding;
final _captureKey = GlobalKey();

class _RuntimePayments implements PaymentRepository, MoyasarPaymentOperations {
  @override
  Future<MoyasarPaymentIntent> preparePayment({
    String? orderId,
    String? subscriptionId,
    double? expectedTotal,
    String? expectedCurrency,
    Map<String, dynamic>? checkoutDraft,
  }) async => const MoyasarPaymentIntent(
    paymentId: 'runtime_mock_payment',
    amount: 12345,
    currency: 'SAR',
    description: 'Synthetic runtime preview',
  );

  @override
  Future<PaymentChargeResult> createSavedCardCharge({
    String? orderId,
    String? subscriptionId,
    double? expectedTotal,
    String? expectedCurrency,
    Map<String, dynamic>? checkoutDraft,
    required String savedCardId,
  }) async => const PaymentChargeResult(
    chargeId: 'runtime_mock_saved_card',
    status: 'initiated',
  );

  @override
  Future<PaymentVerificationResult> verifyCharge(String chargeId) async =>
      PaymentVerificationResult(
        chargeId: chargeId,
        status: 'pending',
        verified: false,
        orderPaymentStatus: 'pending',
      );
}

class _RuntimeSavedCards implements SavedCardsRepository {
  @override
  Future<List<SavedCardModel>> listSavedCards() async => const [];

  @override
  Future<SavedCardModel> saveCard({
    required String number,
    required String expiryMonth,
    required String expiryYear,
    required String cvv,
    required String holderName,
  }) async => SavedCardModel(
    id: 'runtime_mock_saved_card',
    brand: CardBrand.visa,
    last4: '4242',
    holder: holderName,
    expiry: '$expiryMonth/$expiryYear',
  );

  @override
  Future<void> deleteSavedCard(String id) async {}

  @override
  Future<void> setDefaultCard(String id) async {}
}

material_ui.Widget _runtimeApp({
  required AppLanguage language,
  bool addCard = false,
  String? savedCardId,
  bool reducedMotion = false,
}) {
  AppLocale.instance.debugSet(language);
  SupabaseService.debugSetSignedIn(true);
  return MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => CardPaymentCubit(repository: _RuntimePayments()),
      ),
      BlocProvider(
        create: (_) => SavedCardsCubit(repository: _RuntimeSavedCards()),
      ),
    ],
    child: material_ui.MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeClass.dark(),
      locale: AppLocale.instance.locale,
      supportedLocales: const [
        material_ui.Locale('ar'),
        material_ui.Locale('en'),
      ],
      localizationsDelegates: const [
        material_ui.GlobalMaterialLocalizations.delegate,
        flutter_localizations.GlobalWidgetsLocalizations.delegate,
        cupertino_localizations.GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => RepaintBoundary(
        key: _captureKey,
        child: material_ui.MediaQuery(
          data: material_ui.MediaQuery.of(context)
              .copyWith(disableAnimations: reducedMotion),
          child: child!,
        ),
      ),
      home: addCard
          ? const AddCardPage()
          : CardPaymentPage(
              orderId: 'runtime_synthetic_order',
              amount: 123.45,
              currency: 'SAR',
              savedCardId: savedCardId,
            ),
    ),
  );
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is material_ui.TextField &&
      (widget.decoration?.labelText == label ||
          widget.decoration?.hintText == label),
);

Future<void> _advanceAnimations(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 650));

Future<void> _capture(WidgetTester tester, String name) async {
  await _advanceAnimations(tester);
  // Capture the complete app at device resolution. Switching Android's
  // rendering surface during this test can stall the next input event.
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  final image = await boundary
      .toImage(pixelRatio: tester.view.devicePixelRatio)
      .timeout(const Duration(seconds: 30));
  try {
    final data = await image
        .toByteData(format: ui.ImageByteFormat.png)
        .timeout(const Duration(seconds: 30));
    expect(data, isNotNull, reason: name);
    final bytes = data!.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    expect(bytes, isNotEmpty, reason: name);
    final report = _binding.reportData ??= <String, dynamic>{};
    final screenshots = report['screenshots'] ??= <dynamic>[];
    (screenshots as List<dynamic>).add({
      'screenshotName': name,
      'bytes': bytes,
    });
  } finally {
    image.dispose();
  }
}

void main() {
  _binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('production payment and Add Card visual acceptance', (
    tester,
  ) async {
    await tester.pumpWidget(_runtimeApp(language: AppLanguage.english));
    await _advanceAnimations(tester);
    expect(find.byType(CardPaymentPage), findsOneWidget);
    expect(find.byType(CardPreview), findsOneWidget);
    await _capture(tester, 'payment_en_blank');

    final saveCard = find.byType(material_ui.CheckboxListTile);
    expect(
      tester.widget<material_ui.CheckboxListTile>(saveCard).value,
      isFalse,
    );
    await tester.ensureVisible(saveCard);
    for (final selected in [true, false]) {
      await tester.tap(saveCard);
      await _advanceAnimations(tester);
      expect(
        tester.widget<material_ui.CheckboxListTile>(saveCard).value,
        selected,
      );
    }
    await tester.ensureVisible(_field(S.cardNumber));
    await tester.enterText(_field(S.cardNumber), '4');
    await tester.pump(const Duration(milliseconds: 220));
    await _capture(tester, 'payment_en_visa_detection');
    await tester.enterText(_field(S.cardNumber), '4242424242424242');
    await tester.enterText(_field(S.cardHolderName), 'Ahmed Shokry');
    await tester.enterText(_field(S.expiryFormatHint), '1230');
    await _advanceAnimations(tester);
    await _capture(tester, 'payment_en_filled_visa');

    await tester.enterText(_field(S.cardNumber), '5555555555554444');
    await tester.pump(const Duration(milliseconds: 240));
    await _capture(tester, 'payment_en_mastercard_detection');
    await tester.enterText(_field(S.cardNumber), '2233790200000000');
    await tester.pump(const Duration(milliseconds: 240));
    await _capture(tester, 'payment_en_mada_detection');
    await tester.enterText(_field(S.cardNumber), '4242424242424242');
    await tester.enterText(_field(S.cardHolderName), 'Ahmed Shokry');
    await tester.enterText(_field(S.expiryFormatHint), '1230');

    await tester.ensureVisible(_field(S.shortCvvLabel));
    await tester.tap(_field(S.shortCvvLabel));
    await tester.enterText(_field(S.shortCvvLabel), '123');
    await _advanceAnimations(tester);
    expect(find.text('•••'), findsOneWidget);
    await _capture(tester, 'payment_en_card_back_cvv');

    tester.binding.focusManager.primaryFocus?.unfocus();
    await _advanceAnimations(tester);
    await tester.tap(find.byType(CardPreview));
    await _advanceAnimations(tester);
    await tester.drag(find.byType(CardPreview), const Offset(-100, 0));
    await _advanceAnimations(tester);
    await _capture(tester, 'payment_en_manual_swipe_front');

    await tester.pumpWidget(
      _runtimeApp(language: AppLanguage.arabic, reducedMotion: true),
    );
    await _advanceAnimations(tester);
    await _capture(tester, 'payment_ar_full_reduced_motion');

    await tester.pumpWidget(
      _runtimeApp(
        language: AppLanguage.english,
        savedCardId: 'runtime_saved_card',
      ),
    );
    await _advanceAnimations(tester);
    await _capture(tester, 'payment_en_saved_card_processing');

    await tester.pumpWidget(
      _runtimeApp(language: AppLanguage.english, addCard: true),
    );
    await _advanceAnimations(tester);
    expect(find.byType(AddCardPage), findsOneWidget);
    await _capture(tester, 'add_card_en_full');

    await tester.pumpWidget(
      _runtimeApp(language: AppLanguage.arabic, addCard: true),
    );
    await _advanceAnimations(tester);
    await _capture(tester, 'add_card_ar_full');

    await tester.pumpWidget(
      _runtimeApp(language: AppLanguage.english, addCard: true),
    );
    await _advanceAnimations(tester);
    await tester.tap(_field(S.shortCvvLabel));
    await _advanceAnimations(tester);
    await _capture(tester, 'add_card_en_cvv_focus');
    tester.binding.focusManager.primaryFocus?.unfocus();
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    await _advanceAnimations(tester);
    await _capture(tester, 'add_card_en_landscape');
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    await _advanceAnimations(tester);

    await tester.pumpWidget(_runtimeApp(language: AppLanguage.english));
    await _advanceAnimations(tester);
    final navigator = tester.state<material_ui.NavigatorState>(
      find.byType(material_ui.Navigator),
    );
    await _binding.watchPerformance(() async {
      for (var i = 0; i < 8; i++) {
        unawaited(
          navigator.push<void>(
            material_ui.MaterialPageRoute<void>(
              builder: (_) => CardPaymentPage(
                orderId: 'runtime_navigation_$i',
                amount: 123.45,
                currency: 'SAR',
              ),
            ),
          ),
        );
        await _advanceAnimations(tester);
        navigator.pop();
        await _advanceAnimations(tester);
      }
    }, reportKey: 'premium_card_route_frame_times');
  });
}
