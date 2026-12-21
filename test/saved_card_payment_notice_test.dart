import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_state.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/saved_card_payment_notice.dart';

void main() {
  testWidgets('failed redirect offers the same validated charge URL again', (
    tester,
  ) async {
    const transactionUrl = 'https://api.moyasar.com/v1/transactions/charge-1';
    final retriedUrls = <String>[];
    const state = CardPaymentState(
      status: CardPaymentStatus.chargeCreated,
      chargeId: 'charge-1',
      transactionUrl: transactionUrl,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SavedCardPaymentNotice(
            state: state,
            redirectLaunchFailed: true,
            onRetry3DS: retriedUrls.add,
          ),
        ),
      ),
    );

    expect(find.text(S.paymentRetryLater), findsOneWidget);
    expect(find.text(S.paymentContinueAuthentication), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.tap(find.text(S.paymentContinueAuthentication));
    expect(retriedUrls, [transactionUrl]);
    expect(state.chargeId, 'charge-1');
  });

  testWidgets('untrusted redirect URLs never get a retry action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SavedCardPaymentNotice(
            state: const CardPaymentState(
              status: CardPaymentStatus.chargeCreated,
              chargeId: 'charge-1',
              transactionUrl: 'https://attacker.example/transaction',
            ),
            redirectLaunchFailed: true,
            onRetry3DS: (_) => fail('must not offer untrusted URLs'),
          ),
        ),
      ),
    );

    expect(find.text(S.paymentRetryLater), findsOneWidget);
    expect(find.text(S.paymentContinueAuthentication), findsNothing);
  });
}
