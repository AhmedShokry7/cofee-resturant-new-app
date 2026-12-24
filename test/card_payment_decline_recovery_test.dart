import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_payment_repository.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_cubit.dart';
import 'package:new_coffee/features/payment/presentation/views/card_payment_page.dart';

class _DeclinedPayment implements PaymentRepository, MoyasarPaymentOperations {
  int prepareCalls = 0;
  int charges = 0;
  @override
  Future<MoyasarPaymentIntent> preparePayment({
    String? orderId,
    String? subscriptionId,
    double? expectedTotal,
    String? expectedCurrency,
    Map<String, dynamic>? checkoutDraft,
  }) async => MoyasarPaymentIntent(
    paymentId: 'attempt-${++prepareCalls}',
    amount: 68600,
    currency: 'SAR',
    description: 'Subscription',
  );

  @override
  Future<PaymentVerificationResult> verifyCharge(String chargeId) async =>
      PaymentVerificationResult(
        chargeId: chargeId,
        status: 'failed',
        verified: false,
        orderPaymentStatus: 'failed',
      );

  @override
  Future<PaymentChargeResult> createSavedCardCharge({
    String? orderId,
    String? subscriptionId,
    double? expectedTotal,
    String? expectedCurrency,
    Map<String, dynamic>? checkoutDraft,
    required String savedCardId,
  }) async {
    charges++;
    throw StateError('No provider submission permitted in this fixture');
  }
}

void main() {
  setUpAll(() async {
    await (FontLoader('IBM Plex Sans Arabic')
          ..addFont(
            rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
          )
          ..addFont(
            rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'),
          ))
        .load();
  });
  for (final arabic in [false, true]) {
    testWidgets(
      'sandbox rejection explains and reopens a new form / ar=$arabic',
      (tester) async {
        final previous = AppLocale.instance.language;
        AppLocale.instance.debugSet(
          arabic ? AppLanguage.arabic : AppLanguage.english,
        );
        addTearDown(() => AppLocale.instance.debugSet(previous));
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final repository = _DeclinedPayment();
        final cubit = CardPaymentCubit(repository: repository);
        addTearDown(cubit.close);
        await tester.pumpWidget(
          BlocProvider.value(
            value: cubit,
            child: MaterialApp(
              theme: arabic ? ThemeClass.dark() : ThemeClass.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations: true,
                  textScaler: TextScaler.linear(arabic ? 1.5 : 1),
                ),
                child: Directionality(
                  textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
                  child: child!,
                ),
              ),
              home: const CardPaymentPage(
                subscriptionId: 'subscription-1',
                amount: 686,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(S.paymentSandboxNotice), findsNothing);
        expect(cubit.state.chargeId, 'attempt-1');
        await cubit.verifyCharge(
          providerFailureMessage: 'DECLINED: INVALID CARD OR NOT FOUND',
        );
        await tester.pumpAndSettle();
        expect(find.text(S.paymentSandboxCardNotRecognized), findsOneWidget);
        expect(find.text(S.paymentNotCompleted), findsNothing);
        expect(find.text(S.retry), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(S.retry));
        await tester.pumpAndSettle();
        expect(repository.prepareCalls, 2);
        expect(cubit.state.chargeId, 'attempt-2');
        expect(find.text(S.paymentSandboxNotice), findsNothing);
        expect(find.text(S.paymentSandboxCardNotRecognized), findsNothing);
        expect(repository.charges, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
