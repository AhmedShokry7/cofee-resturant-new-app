import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_payment_repository.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_cubit.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_state.dart';
import 'package:new_coffee/features/payment/presentation/views/card_payment_page.dart';

class _RecoveringPayment
    implements PaymentRepository, MoyasarPaymentOperations {
  int prepareCalls = 0;
  int verifyCalls = 0;
  int chargeCalls = 0;

  @override
  Future<MoyasarPaymentIntent> preparePayment({
    String? orderId,
    String? subscriptionId,
    double? expectedTotal,
    String? expectedCurrency,
    Map<String, dynamic>? checkoutDraft,
  }) async {
    if (++prepareCalls == 1) throw TimeoutException('private server details');
    return const MoyasarPaymentIntent(
      paymentId: 'reserved-intent',
      amount: 8820,
      currency: 'SAR',
      description: 'Checkout',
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
    chargeCalls++;
    throw StateError('No charge should be created');
  }

  @override
  Future<PaymentVerificationResult> verifyCharge(String chargeId) async {
    verifyCalls++;
    throw StateError('No payment was submitted');
  }
}

void main() {
  test(
    'a late reservation cannot be submitted by a different checkout',
    () async {
      final payments = _RecoveringPayment()..prepareCalls = 1;
      final cubit = CardPaymentCubit(repository: payments);
      addTearDown(cubit.close);
      cubit.start(checkoutDraft: const {'idempotency_key': 'first'});
      final old = cubit.prepareForSubmission();
      cubit.start(checkoutDraft: const {'idempotency_key': 'second'});
      final current = cubit.prepareForSubmission();
      expect(await old, isNull);
      expect((await current)?.chargeId, 'reserved-intent');
      expect(await cubit.prepareForSubmission(), isNull);
      expect(payments.prepareCalls, 3);
    },
  );

  for (final method in ['card', 'mada', 'stc_pay']) {
    testWidgets('leaving $method before submission reserves nothing', (
      tester,
    ) async {
      final payments = _RecoveringPayment();
      final cubit = CardPaymentCubit(repository: payments);
      addTearDown(cubit.close);
      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            theme: ThemeClass.light(),
            home: CardPaymentPage(
              paymentMethod: method,
              checkoutDraft: const {
                'idempotency_key': 'draft',
                'expected_total': 88.20,
                'expected_currency': 'SAR',
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsWidgets);
      expect(payments.prepareCalls, 0);
      if (method == 'stc_pay') {
        final submit = find.text(S.sendVerificationCode);
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(payments.prepareCalls, 0);
        await tester.enterText(find.byType(EditableText).first, '0500000000');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(payments.prepareCalls, 1);
        expect(find.text(S.paymentPreparationUnavailable), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      expect(payments.prepareCalls, method == 'stc_pay' ? 1 : 0);
      expect(payments.chargeCalls, 0);
    });
  }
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

  for (final fixture in [
    (language: AppLanguage.english, width: 390.0, scale: 1.0, dark: false),
    (language: AppLanguage.arabic, width: 390.0, scale: 1.4, dark: false),
    (language: AppLanguage.arabic, width: 840.0, scale: 1.0, dark: true),
  ]) {
    for (final method in ['stc_pay', 'card']) {
      final name = '${fixture.language.code}-${fixture.width.toInt()}-$method';
      testWidgets('preparation failure explains and recovers once: $name', (
        tester,
      ) async {
        SupabaseService.debugReset();
        final previous = AppLocale.instance.language;
        AppLocale.instance.debugSet(fixture.language);
        addTearDown(() => AppLocale.instance.debugSet(previous));
        tester.view.physicalSize = Size(fixture.width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final payments = _RecoveringPayment();
        final cubit = CardPaymentCubit(repository: payments);
        addTearDown(cubit.close);
        var refreshedDrafts = 0;
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          BlocProvider.value(
            value: cubit,
            child: MaterialApp(
              theme: fixture.dark ? ThemeClass.dark() : ThemeClass.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(fixture.scale),
                  disableAnimations: true,
                ),
                child: Directionality(
                  textDirection: fixture.language.isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: RepaintBoundary(key: boundaryKey, child: child!),
                ),
              ),
              home: CardPaymentPage(
                paymentMethod: method,
                checkoutDraft: const {'idempotency_key': 'original-draft'},
                onRetryPrepare: () async {
                  refreshedDrafts++;
                  cubit.start(
                    checkoutDraft: const {'idempotency_key': 'refreshed-draft'},
                  );
                  await cubit.prepareMoyasarPayment();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(cubit.state.status, CardPaymentStatus.paymentFailed);
        expect(find.text(S.paymentPreparationUnavailable), findsOneWidget);
        expect(find.text(S.retry), findsOneWidget);
        expect(find.textContaining('private server details'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final picture = await boundary.toImage(pixelRatio: 1);
          final bytes = await picture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final file = File('.tmp/payment-restart23-visual/$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          picture.dispose();
        });
        await tester.tap(find.text(S.retry));
        await tester.pumpAndSettle();
        expect(refreshedDrafts, 1);
        expect(payments.prepareCalls, 2);
        expect(payments.chargeCalls, 0);
        expect(payments.verifyCalls, 0);
        expect(cubit.state.status, CardPaymentStatus.chargeCreated);
        expect(cubit.state.paymentAmountMinor, 8820);
        expect(find.text(S.paymentPreparationUnavailable), findsNothing);
        expect(find.text(S.retry), findsNothing);
        if (method == 'stc_pay') {
          expect(find.text(S.stcPhoneInstruction), findsOneWidget);
        } else {
          expect(find.byType(TextFormField), findsWidgets);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
